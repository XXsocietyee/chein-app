# a11y-dt r3 receipt (branch `design/r3-a11y`)

Lane area: Dynamic Type up to AX5, VoiceOver labels/order/traits, Reduce Motion, contrast, 44 pt targets on every player screen.
Code-only, cloud-verified (no Swift compiler / simulator in the cloud). Gates per run: generate_project, check_scaffold,
check_a11y_lint (0 current), contract_ratchet --check (new 0), check_design_consistency (PASS).
No MP section added, removed or reordered by this lane (OWNER RULE): fixes are sizing, traits and labels only.

## Run 1 (2026-11-27)

Whole-tree scans done first (player files; Merchant / Fixture / Diagnostics / *SectionView skipped):
- `repeatForever` animations without a Reduce Motion check: **0**.
- `onTapGesture` without a button trait / action nearby: 17 hits reviewed; all either have an adjustable/custom
  accessibility action (journey settle step dots, medal stack), are map coordinate pickers with a text alternative,
  are tap-to-skip on a moment that also has a Done button, or are fixtures. No change needed.
- Button labels with a fixed frame < 44 pt and no min-hit wrapper: 0 real (all hits already wrap to 44).
- **Text inside a fixed-size circle/tile** (clips at AX sizes): 13 hits → fixed below.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/index/index` (Home tab root) | `HomeFeedView.swift`, `HomeSearchTabParityViews.swift` (hero) | ✓ (mp-home owns order) | Verified: rails switch to full-width rows at AX sizes, banner autoplay stops for Reduce Motion + VoiceOver, page dots hidden, avatar/city 44 pt, greeting header trait. No change needed. | Done |
| `pages/roam/index` (Roam map home) | `NativeR2/MapHome/RoamMapHomePanel.swift` | ✓ (mp-roam owns order) | Verified: panel handle is adjustable for VoiceOver (peek/medium/large value), peek height scaled for Dynamic Type and capped at 40 %. No change needed. | Done |
| `pages/member/index` (Me tab root, passport block) | `PassportView.swift` (`actions`) | ✓ (mp-mine owns order) | 票夹 / 钱包 / 消息 capsule row → `AnyLayout` VStack at AX sizes (same buttons, same order), so labels no longer break one glyph per line; stamp grid / badge rail already adapt (verified) | Done |
| City ordered run (`subpackageJourney` city route list) | `CityOrderedMapView.swift` | ✓ | Stop number circle 28 pt → `@ScaledMetric(relativeTo: .footnote)` | Done |
| `pages/activity` official route detail | `E1OfficialRouteParts.swift` | ✓ | Route node number circle 28 pt → `@ScaledMetric(relativeTo: .body)` | Done |
| Growth leaderboard (`subpackageMember` rank) | `GrowthLeaderboardView.swift` (podium) | ✓ | Podium place badge 28 pt → `@ScaledMetric(relativeTo: .caption)` | Done |
| `pages/club/*` rows | `ClubKit/ClubR1Kit.swift` (`ClubR1Row`) | ✓ | Initial tile 32 pt (`.headline`) → `@ScaledMetric(relativeTo: .headline)` | Done |
| Questo accusation (`pages/playkit`) | `PlayKitQuestoViews.swift` (`PlayKitAccusationView`) | ✓ | Suspect initial circle 52 pt → `@ScaledMetric(relativeTo: .title3)` | Done |
| `subpackageMember` participants (常用出行人) | `ProfileParticipantsView.swift` | ✓ | Name initial circle 40 pt → `@ScaledMetric(relativeTo: .headline)` | Done |
| City deed card (roam city board) | `CityKit/CityDeedCard.swift` | ✓ | Owner avatar letter 22 pt → `@ScaledMetric(relativeTo: .caption)` | Done |
| Settings › marketing consents | `AccountComplianceViews.swift` | ✓ | Merchant initial / logo tile 36 pt → `@ScaledMetric(relativeTo: .body)` (logo and initial stay the same size) | Done |
| Blind taste (`pages/playkit` legacy kit) | `PlayKitLegacyViews.swift` (`PlayKitBlindSteps`, new private view) | ✓ | Step number circle 36 pt → `@ScaledMetric(relativeTo: .body)`; three steps `ViewThatFits` HStack → VStack at AX sizes / long English; combined VoiceOver sentence kept | Done |
| Journey record (`subpackageJourney` narrative) | `JourneyNarrativeView.swift` | ✓ | Found-count ring 88 pt → `@ScaledMetric(relativeTo: .title)` capped at 132; number scales down (0.5) instead of clipping | Done |
| Club month calendar (design component) | `ClubComponents.swift` (`E3MonthGrid`) | ✓ | Seven 38 pt day circles capped at `.xxxLarge` (as Calendar's month grid); each day keeps its VoiceOver label | Done (only fixture-hosted today) |

## Run 2 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Gates as above.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| City orientation run map (`subpackageJourney`) | `NativeR2/CityOrientation/CityOrientationRunView.swift` (teammate annotation) | ✓ (mp-journey owns order) | Teammate initial 28 pt → `@ScaledMetric(relativeTo: .caption)` capped at 44 (Maps-pin size, never covers the route); `.regularMaterial` disc instead of translucent fill so the letter reads on any map tile; VoiceOver hears the team name, not the initial | Done |
| `pages/template/index` (Publish tab root, template shelf) | `DiscoveryTemplateBrowserView.swift`, `+Port.swift`, `TemplateShelfArt.swift` | ✓ (mp-publish owns order) | Row artwork (60/72 pt scaled) capped at 96 pt so the title keeps the row at AX5 (Music list artwork rule; also fixes search result rows that share `DiscoveryTopicCoverThumb`); shelf header picture capped at 240 pt (was 180 × AX5 ≈ 560 pt); featured page view 16:13 → 2:3 at accessibility sizes so title + meta are not cut off. Toolbar items, menu and sections unchanged | Done |
| `pages/member/index` passport actions (16:37 sweep `ia-passport`) | `PassportView.swift` (`action`) | ✓ | Labels `.caption` → `.footnote` medium (was "tiny"); contrast checked: brand #33363C on the bordered fill ≈ 9:1 light, #F8F8F8 ≈ 10:1 dark (≥ 4.5:1). AX stacking from run 1 kept | Done |
| `subpackageMember` ticket wallet (票夹) | `TicketWalletView.swift` (row), `TicketWalletDetailView.swift`, `TicketPassSheet.swift` | ✓ (mp-mine owns order) | Row cover 60 pt scaled → capped at 96 pt so title/date/place keep the width at AX5. Detail + pass sheet audited: QR band already shrinks at AX sizes, labels present. | Done |
| `pages/club/*` (Club tab root) | `ClubHomeView.swift` | ✓ (mp-club owns order) | Audit: system `List`/`Label` rows, no fixed sizes, no `font(.system)`, event rows wrap. No change needed | Done |

## Run 3 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep 17:24 (build 070117595) a11y sheets read: `en-a11y-roam-ax5.jpg`
(peek title wraps cleanly, map controls fine), `en-a11y-badges-ax5.jpg` (single-column badges at AX5, OK),
`en-a11y-passport-ax5.jpg` renders the badge wall under a dimmed launch overlay (see For other lanes).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| City orientation run (`subpackageJourney`) team stack | `NativeR2/CityOrientation/CityOrientationRunView.swift` (`CityOrientationTeamStack`) | ✓ | "N teams on the route" `lineLimit(1)` → 2 lines + 0.85 scale, never truncated in long English at AX5; face pile 24 pt → `@ScaledMetric(.caption)` capped 36, hidden at AX sizes (already VoiceOver-hidden; the count sentence carries the meaning) | Done |
| `pages/roam/index` (Roam map, floating controls) | `RoamBrowserView.swift` (`RoamMapGlassControl`) | ✓ (mp-roam owns order) | Rules / open-map circles scaled from 50 pt without a cap → capped at 72 pt so rules · GO · map fit 375 pt at AX5. Result rows (`RoamItemRow`, 60 pt art, combined element), search field 44 pt, peek line 44 pt + combined: audited, no change | Done (`en-a11y-roam-ax5.jpg`) |
| `subpackageMember` im list (inbox, `im/list/index`) | `IMInboxViews.swift` (`IMInboxRow`) | ✓ (mp-mine/mp-nav own order) | Audit: avatar 44 pt at AX sizes, name/time stack ≥ xxLarge, combined row, muted glyph labelled. No change | Done |
| `subpackageMember` im chat (system notice card) | `MessagingHistoryView.swift` (`MessagingBubble.noticeCard`) | ✓ | Bell tile 36 pt fixed with a `.body` glyph (clipped at AX sizes) → `@ScaledMetric(.body)` capped 60 | Done |
| Chat message cards | `MessagingMessageDetailView.swift` | ✓ | Audit: icon tile scaled + hidden at AX sizes. No change | Done |
| Club channel chat (`pages/club/*` channel, `d4-channel-chat`) | `ClubChannelMessagingView.swift` (`ChannelBurstGroupCard`, `ClubChannelMemberRosterSheet`) | ✓ (mp-club owns order) | Sender initial circle 28 pt and roster initial 32 pt (text in a fixed circle, clipped at AX sizes) → `@ScaledMetric(.subheadline)` capped 48 / 52, letter scales down instead of clipping. Send button 44 pt labelled, Reduce Motion respected on scroll: audited. `NativeChannelMessage*` (context avatar 40 pt art, no text) audited, no change | Done |

## Run 4 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep index still 17:24 (build 070117595); a11y sheets unchanged since run 3.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/square/index` list (post card `cy-post-card`) | `SquareXcxPostCard.swift` | ✓ (mp-activity owns order) | Club · badge/level line: one line at normal sizes; at AX sizes it stacks (`AnyLayout` VStack) and wraps to 2 lines instead of truncating long English club names; 认证 mark 12 pt → `@ScaledMetric(.headline)` so it grows with the name | Done |
| `pages/square/detail` (post head, actions, medal pill) | `SquareComponents.swift` (`SquarePostContent`), `SquareDetailView.swift` | ✓ | Verified mark scaled as above; post like button now reads "Like / Unlike" + value "N likes" + selected trait (same as the comment-row like; before it was only the count); medal images 20 pt → `@ScaledMetric(.subheadline)` capped 40. Comment like / reply / follow badge 44 pt: audited, no change | Done |
| Club channel pins (`pages/club/*` channel) | `NativeChannelMessagePinsView.swift` | ✓ (mp-club owns order) | Pin rows get a VoiceOver hint "Shows this message in the chat." / 在聊天中显示这条消息 when they can jump; reorder via Edit, swipe Remove, `ContentUnavailableView` empty/failed states, Done in the cancellation slot: audited | Done |
| Club channel search | `NativeChannelMessageSearchView.swift` | ✓ | Same hint on result rows; day section headers already `.isHeader`, chevron hidden, fields labelled, empty state native: audited | Done |
| `pages/team/*` (team home, seats, create, nearby, session team) | `TeamHomeView.swift`, `TeamPageParityViews.swift`, `TeamSeatFactsViews.swift`, `SessionTeamViews.swift`, `NearbyTeamViews.swift`, `TeamCreateView.swift`, `TeamComponents.swift` | ✓ (mp-activity owns order) | Audit: no fixed text frames, no `lineLimit(1)`, no tap gestures without traits, no unbounded animations; member avatar 32 pt is an image beside wrapping text (fine at AX5). No change | Done |
| `pages/square/*` cloud feed (kudos, completed activities) | `SquareCloudFeedViews.swift` | ✓ | Audit: face pile VoiceOver-hidden inside a combined element, kudos text wraps to 2 lines, 56 pt cover is an image beside wrapping text. No change | Done |
| `pages/coop/list`, `pages/coop/invite` (player cooperation invites) | `CooperationFlowWorkbench.swift` (`CoopInviteCardLabel`) | ✓ (mp-activity owns order) | Cover scaled without a cap (56 → ≈170 pt at AX5) → capped 96 pt; partner · status line stacks without the "·" at AX sizes and the partner wraps to 2 lines instead of truncating | Done |
| `pages/coop/nearby` (nearby venue card) | `CoopListCardExtras.swift` (`NearbyMerchantCardChrome`, `NearbyMerchantAddressLine`) | ✓ | Default cover capped at 96 pt (was unbounded); pin 12 pt → `@ScaledMetric(.footnote)`, chevron 14 pt → `@ScaledMetric(.body)` so glyphs track the text | Done |
| `pages/coop/finance`, `pages/coop/settlement-detail`, `pages/coop/invite-detail` | `CoopFinanceProfitView.swift`, `CoopFinanceSummarySection.swift`, `CoopSettlementDetailView.swift`, `CooperationInviteDetailView.swift` | ✓ | Audit: system `LabeledContent` rows (stack at AX sizes), monetary values `monospacedDigit`, timeline dot decorative + hidden, 44 pt minimum on finance actions, hero cover fixed 150 pt is an image. No change | Done |
| `subpackagePass/reveal` (pass / object reveal) | `RevealChoreographer.swift`, `PlayObjectCardRevealView.swift`, `PlayKitSpatialRevealView.swift`, `TopicPurchaseRevealMount.swift` | ✓ (mp-activity owns order) | Audit: choreographer takes Reduce Motion + Low Power, card flip jumps to the final frame, AR decorative motion finishes immediately under Reduce Motion. No change | Done |

## Run 5 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep index still 18:06 (build 070117595); a11y sheets unchanged.
`.lineLimit(1)` audit (132 hits in player files): tab-root rows and their direct rows first.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/index/index` feed (`v2-fcard` tags, `v3-reco-club`) | `HomeFeedView.swift` (`HomeFeedCard`, `HomeFeedFeaturedFacts`) | ✓ (mp-home owns order) | The two MP category chips sit side by side at normal sizes and stack (`AnyLayout` VStack) at AX sizes, 2 lines each, instead of truncating; featured club line 1 → 2 lines at AX sizes | Done |
| P21 running-session mini bar (all tab roots) | `ActiveSessionMiniBar.swift` | ✓ | Icon tile fixed 36 pt with a `.body` glyph (clipped at AX sizes) → `@ScaledMetric(.body)` capped 52 pt; title/value stay one line (Music mini-player pattern), combined element + hint already present | Done |
| `pages/roam/index` 附近 list | `NativeR2/MapHome/RoamMapHomeSheet.swift` (`RoamMapHomePinRow`) | ✓ (mp-roam owns order) | Title 1 → 2 lines and kind · distance stacks at AX sizes (separator dropped and VoiceOver-hidden) instead of truncating | Done |
| `pages/topic/index` route stops | `TopicXcxSections.swift` (`TopicXcxRouteSection`) | ✓ (mp-publish owns order) | Stop address (Maps link) 1 → 3 lines at AX sizes | Done |
| `pages/member/index` card buttons | `MemberHomeHeader.swift` | ✓ | Left to mp-mine (18:15 sweep: they own the `ViewThatFits` fix for 开始探索 / 票夹); asset values `lineLimit(1)` + scale are numbers, fine | Skipped (other lane) |
| Club fixtures `E3PostCard` | `ClubComponents.swift` | — | Fixture-only (`DesignFixtures/E3Fixtures.swift`), skipped | Skipped |
| `pages/topic/index` 章节卡片 rail | `TopicChapterCardsSection.swift` (`TopicChapterCardView`) | ✓ (mp-publish owns order) | 156 pt rail card: title and meta 1 → 3 lines at AX sizes (one AX5 line held ~4 glyphs) | Done |
| `pages/topic/index` 附近组队 card | `TopicTeamsCard.swift` | ✓ | Team name and meeting place 1 → 2 lines at AX sizes | Done |
| Journey report / roam live stats / play lead bar | `JourneyReportViews.swift`, `RoamLiveSessionView.swift`, `MPGap/PlayRoam/PlayLeadBar.swift` | ✓ | Audit: `lineLimit(1)` hits are numbers with `minimumScaleFactor` (score, stop count, live values) or a short role tag beside a spacer; Reduce Motion already gates numeric transitions. No change | Done |

## Run 6 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep index still 18:06 (build 070117595); a11y sheets unchanged.
`.lineLimit(1)` audit continued (receipt Not done list, then single-hit files A–I).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| City deed board (roam city) mini deed | `CityKit/CityDeedCard.swift` (`mini`) | ✓ (mp-roam owns order) | 160 pt AX card: district band and place title 1 → 2 lines at AX sizes instead of truncating; compact/large photo title keeps 1 line + scale (fixed-height photo), sheet header already `ViewThatFits` | Done |
| People pile / invite card | `NativeR2/Social/CYPeopleComponents.swift` | ✓ | Audit: "+N" is a number with min 44-ish capsule; "Later" is short; buttons `ViewThatFits` HStack → VStack. No change | Done |
| Step checklists (first roam, ticket wallet, club create, publish wizard, city) | `NativeR2/Components/CYStepChecklist.swift` (`doneRow`) | ✓ | Done-step row: title + summary side by side, 1 line each → at AX sizes `AnyLayout` VStack, title 3 lines, summary 2; thumbnail 28 pt → `@ScaledMetric(.body)` capped 44. Header ring numbers already scale 0.5 | Done |
| Story reader | `NativeR2/Story/NR2StoryReaderParts.swift` | — | Story-flow is on hold (brief), skipped | Skipped |
| `pages/club/*` rows (`ClubR1Row`) | `ClubKit/ClubR1Kit.swift` | ✓ (mp-club owns order) | Row subtitle 1 → 2 lines at AX sizes | Done |
| Club home pinned notices | `ClubCommunityViews.swift` (`ClubCommunityFeedView` notice row) | ✓ | Notice summary 1 → 2 lines at AX sizes | Done |
| Club detail inline leaderboard | `ClubDetailR8Mounts.swift` (`ClubInlineLeaderboardRows`) | ✓ | Nickname 1 → 2 lines at AX sizes (meta line already wraps) | Done |
| In-game channel entry (`pages/play` chat row) | `InGameChannelEntryViews.swift` (`InGameChannelRowButton`) | ✓ (mp-journey owns order) | Last-message preview 1 → 2 lines at AX sizes (Messages pattern) | Done |
| Single-hit files A–G (`ActivityPublishingWizardView`, `BundleShelfView`, `CastViews`, `CityArrivalEvidenceView`, `CityGamePanel`, `CityDiceKit`, `CityLiveOnMap`, `ClubEnrollmentView`, `ClubOperationsViews`, `ClubPostImagePicker`, `E1CommerceComponents`, `FreeExplorationViews`, `GlobalSearchView`, `GrowthLeaderboardView`) | — | ✓ | Audit: hits are prices / codes / counts with `minimumScaleFactor`, monograms in scaled circles, short button labels, or the search capsule that must stay one line (16:37 sweep fix). No change | Done |
| Play tools › journal (`pages/play` lead sheet) | `MPGap/PlayRoam/PlayToolsAndLeadSheetView.swift` (`PlayJournalListView`) | ✓ (mp-journey owns order) | Entry excerpt 1 → 3 lines at AX sizes | Done |
| Object card collection tile | `ObjectCardViews.swift` (`ObjectCardTile`) | ✓ | Place line 1 → 2 lines at AX sizes (grid already single-column there) | Done |
| `pages/templatedetail` head | `TemplateDetailXbChrome.swift` (`TemplateXbHead`) | ✓ (mp-publish owns order) | Publisher 1 → 2 lines at AX sizes (head already stacks) | Done |
| Object card pile / grid (`pages/playkit`) | `MPGap/PlayRoam/PlayRoamRound4Views.swift` (`ObjectCardPileAndGridView`) | ✓ | Grid tile title 1 → 2 lines at AX sizes | Done |
| Club detail member strip (MP `buildMemberStrip`) | `MPGap/Club/ClubGapManageExtensions.swift` (`ClubGapMemberAvatarStrip`) | ✓ (mp-club owns order) | Four names under avatars 1 → 2 lines at AX sizes (each slot ≈ 70 pt) | Done |
| Single-hit files M–T (`ClubGapRemainingViews`, `PlayNavBubbleOverlay`, `PlayRoamRound2Views`, `MPPassEntries`, `CityOrientationFinishSummaryView`, `CityOrientationNavComponents`, `NativeFreeExploreMapView`, `PlayKitQuestionForms`, `ProjectEditFlowParity`, `RequestReferenceRow`, `RoamExplorationExportView`, `RoamFinishReportView`) | — | ✓ | Audit: numbers/ETA/dates/reference codes with `minimumScaleFactor`, a map bubble (short by design), cover chips, file name with middle truncation, picker ticks. No change | Done |

## Run 7 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep 18:54 (build 1300a48db) a11y sheet read: `en-a11y-badges-ax5.jpg` /
`en-a11y-passport-ax5.jpg` show the "3/6" ring at 56 pt beside an AX5 title (count glyphs ~8 pt); `en-a11y-roam-ax5.jpg` OK.
Not done list from run 6 worked.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` 徽章墙 / 收集册 progress (`en-a11y-badges-ax5.jpg`) | `DesignSystem/CYCollectible.swift` (`CYCountRing`), `DesignSystem/CYAlbum.swift` (`CYAlbumProgressRing`, real badge wall + stamp album) | ✓ (mp-mine owns order) | Ring grows at accessibility sizes (1.6x / 1.4x capped 140 pt) so the count tracks the large title beside it; Reduce Motion + labels unchanged | Done |
| Event / activity join rows (P2 "Starts in", club + home event cards) | `NativeR2/Components/CYJoinCountdownRow.swift` | ✓ | At AX sizes `AnyLayout` VStack: Join button moves under title · countdown · subtitle (same order) so the title keeps the width; subtitle 1 → 2 lines at AX sizes | Done |
| Medal deck (成就 medals) | `DesignSystem/CYMedalStack.swift` (`CYMedalDeck`) | ✓ | Medal subtitle 1 → 2 lines, centered (name already 2) | Done |
| Pass verified face (`subpackagePass`) | `DesignSystem/CYPassVerified.swift` | ✓ (mp-activity owns order) | Activity title 1 → 2 lines centered, 0.85 scale, instead of truncating long English | Done |
| `pages/square` publish › pick activity | `DesignSystem/CYSquareActivityPicker.swift` | ✓ | Activity name 1 → 2 lines | Done |
| Remaining DesignSystem / Components / NativeR2 single hits (`CYTicketPass`, `CYClubCards`, `CYMapChrome`, `CYPurchaseMotion`, `CYScan`, `CYOnboarding`, `CYCelebrationViews`, `CYSharedStates`, `CYShareCard`, `CYLoadingChoreography`, `CYChapterFlip`, `CYInPlaceResult`, `CYBalanceHero`, `CYGlassCarousel`, `CYStepChecklist` ring, `CYRecordStatGrid`, `CYCountdown`, `CYRing`, `CYLiveCounter`, `CYStatPill`, `PassportView` action, `QuestifyMotionComponents`, `MotionR2Metrics`, `IslandOverlay` compact, `NativeGameTimedKit`) | — | ✓ | Audit: numbers / timers / prices with `minimumScaleFactor`, a redacted skeleton, share-card renders (fixed image), the island compact one-liner (system pattern), and the passport action already `ViewThatFits` with a 2-line fallback. No change | Done |

## Run 8 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep 19:36 (build 3568fe51b) a11y sheets read: `en-a11y-badges-ax5.jpg` still shows the
small 3/6 ring because the build predates run 7's ring fix (not yet in combined-r7); `en-a11y-roam-ax5.jpg` OK.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `.lineLimit(1)` audit, files with 2+ hits | `PlayKitTimedChallengeView.swift`, `JourneyNarrativeView.swift` (+ files already audited in runs 5–7) | ✓ | Audit: clock / result value / found count are numbers with `minimumScaleFactor`. No change | Done |
| City board status tags + district chips (roam city, `subpackageJourney` city) | `CityKit/CityTokens.swift` (`CityStatusTag`, `CityDistrictChip`) | ✓ (mp-roam / mp-journey own order) | Chip text truncated at AX sizes → wraps (status 3 lines, district 2) and the outline turns from a capsule into a `CYRadius.md` rounded rect so wrapped text is not clipped by the oval | Done |
| `pages/roam/index` map tab root + every `CYMapScaffold` screen (city run, free explore, nearby teams…) | `DesignSystem/CYMapChrome.swift` (`CYMapScaffold`) | ✓ | VoiceOver order: top controls, floating actions and the panel are now `.contain` groups ranked 3 / 2 / 1 above the map, so the reading order is controls → GO · rules · open map → list panel → map pins (before: rules / open-map sorted in with the map pins by position, only GO was lifted). Layout and hit-testing unchanged | Done (`en-a11y-roam-ax5.jpg`) |
| `pages/index/index` (Home: banner vs greeting row) | `HomeFeedView.swift`, `HomeSearchTabParityViews.swift` | ✓ (mp-home owns order) | Audit: banner, greeting and feed sit in one scroll in MP order with no floating overlay, so VoiceOver follows the visual order; banner art hidden, title read. No change | Done |
| Chapter flip gate (`pages/play` chapter transition) | `DesignSystem/CYChapterFlip.swift` | ✓ (mp-journey owns order) | Contrast audit of white-opacity text on the ink0 → indigo #1B1E4A ground (worst case, bottom): "tap to continue" 0.5 → 4.9:1, chapter meta 0.6 → 6.5:1, subtitle 0.72 → 8.7:1 (all ≥ 4.5:1). Only other low-opacity text hit is the DEBUG ART fixture label. No change | Done |

## Run 9 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (clean). Sweep 20:11 (build a250afd77) a11y sheets read: still predate runs 7–8 (ring 3/6 small at AX5,
roam OK), so the re-read stays open. 44 pt pass on icon-only `.plain` / `.borderless` buttons (scripted: Button label = SF Symbol only,
no ≥ 44 frame): 16 hits, 8 real (glyph-sized hit area); the rest are full rows with `contentShape` or already use `editorHitTarget` / 78 pt tiles.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` member-area popup (chat / export sheet header) | `MemberAreaPopupSurfaces.swift` | ✓ (mp-mine owns order) | Close ⓧ glyph (`.title2`, ~28 pt) → 44 × 44 hit area, same glyph | Done |
| `pages/roam/*` official arrival overlay header | `RoamOfficialArrivalSection.swift` | ✓ (mp-roam owns order) | Close ⓧ → 44 × 44 hit area | Done |
| `pages/roam/*` nearby place sources | `RoamNearbyParityExtras.swift` | ✓ | Copy-source-link glyph → 44 × 44 hit area | Done |
| `pages/square/*` cloud feed card + composer | `SquareCloudFeedViews.swift`, `SquareCloudComposerView.swift` | ✓ (mp-activity owns order) | Post actions ⋯ and composer chip clear ⓧ → 44 × 44 hit area | Done |
| Club channel voice message (`pages/club/*` channel) | `NativeChannelInlineMediaViews.swift` | ✓ (mp-club owns order) | Play/stop glyph (`.largeTitle`) → min 44 × 44 so it never drops under at small sizes | Done |
| `pages/club/*` apply (proof images) | `MPGap/Club/ClubGapRound4Views.swift` | ✓ | Delete-proof trash glyph → 44 × 44 hit area | Done |
| `pages/publishkit` hint ladder editor | `TemplateHintLadderFields.swift` | ✓ (mp-publish owns order) | Remove-layer ⊖ glyph → 44 × 44 hit area | Done |

## Run 10 (2026-11-27, half-hourly)

Rebased on `origin/design/r3-a11y`. Coordinator 20:55 finding for this lane worked first; 16:37 `ia-passport` capsule contrast
re-checked (already `.footnote.weight(.medium)`, brand on bordered fill ~9:1, stacks at AX sizes): no change.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/member/*` passport (sweep fixture) | `DesignFixtures/E5bFixtures.swift`, `DesignFixtureRegistry.swift` | ✓ (mp-mine owns order) | `a11y-passport-ax5` now mounts the passport page (`IAPassportFixture`: stamp ring, badge rail 2 of 6, action capsules) at AX5; the badge wall at AX5 moved to its own `A11yBadgesAX5Fixture` under `a11y-badges-ax5` (release-exclusion audit + view map updated) | Done (next sweep: `a11y-passport-ax5`) |
| `pages/club/*` calendar (month prev / next) | `ClubCalendarSessionRows.swift` | ✓ (mp-club owns order) | Borderless chevrons in a `List` row had a glyph-sized hit area → label min 44 × 44 + `contentShape` | Done |
| `pages/club/*` channel poll composer | `GroupPollViews.swift` | ✓ | Remove-option ⊖ → 44 × 44 hit area | Done |
| `pages/publishkit` condition value editor | `NativeConditionAuthorFieldForm.swift` | ✓ (mp-publish owns order) | Remove ⊖ and move-up ↑ (adjacent, borderless) → 44 × 44 each, so they no longer share one small target | Done |
| Contrast, multi-line `.opacity(` foregrounds | `CYOnboarding.swift`, `CYShareCard.swift`, `CYChapterFlip.swift`, `CYDesignedCover.swift`, `CYSignature.swift` | — | Audit: onboarding body white 0.6 on indigo/ink ≈ 6.5:1; share-card brand black 0.55 on light ≈ 5:1; chapter meta 0.66 ≈ 7:1; cover watermark + DEBUG ART label decorative / debug only, hidden. No `textSecondary.opacity(<0.75)` on text. No change | Done |
| Reduce Motion, looping / symbol effects | `FogOverlayLayer.swift` (+ `RoamFogMapView`), `GrowthCenterView`, `ChanceKits`, `RoamStampCameraView`, `PassMarketViews` | — | Audit: every `repeatForever` file reads Reduce Motion; fog shimmer and wipes are off under Reduce Motion (caller passes `shimmer: !reduceMotion`, crossfade instead); remaining `symbolEffect` / `.contentTransition(.symbolEffect)` are system effects that follow Reduce Motion. No change | Done |

| `pages/member/*` settings account card | `SettingsView.swift` (`SettingsAccountCard`) | ✓ (mp-mine owns order) | Initial is `.title` inside a fixed 60 pt circle (clips at AX sizes) → `@ScaledMetric(relativeTo: .title)` circle | Done |
| `pages/playkit` accusation confirm panel | `PlayKitQuestoViews.swift` (`confirmPanel`) | ✓ (mp-journey owns order) | Suspect initial `.pageTitle` in a fixed 72 pt circle → `@ScaledMetric(relativeTo: .largeTitle)` circle (same as the 52 pt list initial) | Done |
| VoiceOver, `.onTapGesture` without button trait | `JourneyReportViews`, `CityMomentView`, `SettingsAboutView`, `CYMedalStack`, `CYPlayerKit`, `IMExpandedViews`, `E1TicketCard` | — | Audit: every hit carries `.isButton` / `accessibilityAction` / adjustable action, is a skip-animation tap with a real button beside it, or is a map with `.allowsDirectInteraction` + a VoiceOver button (use map centre). No change | Done |

## Run 11 (2026-11-27, hourly)

Merged `origin/ui/combined-r7` (405948d58). Sweep 21:09 (build 405948d58) a11y sheets read: build predates run 10, so
`a11y-passport-ax5` still shows the badge wall. `en-a11y-badges-ax5.jpg`: ring grows (run 7 visible) but its unfilled track is
invisible on the grouped background (bgRaised ≈ page). `en-a11y-roam-ax5.jpg`: large title, ··· / i / Go / map controls ≥ 44 pt, OK.
Fixed-height scan, multi-line: `.frame(height:)` closing an H/V/ZStack that holds unlimited `Text` (10 hits; 4 real, the rest are
cover/photo boxes with a centred glyph, a 168 pt QR, a 240 × 150 video thumb or already `lineLimit(1)` + scale).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` 徽章墙 / 收集册 progress (`en-a11y-badges-ax5.jpg`) | `DesignSystem/CYCollectible.swift` (`CYCountRing`), `DesignSystem/CYAlbum.swift` (`CYAlbumProgressRing`) | ✓ (mp-mine owns order) | Ring track `bgRaised` → system `.quaternary` so the "remaining" half is visible (non-text contrast) in light and dark | Done |
| `pages/roam/*` roam-runner sheet head | `MPGap/PlayRoam/RoamRunnerDetailView.swift` | ✓ (mp-roam owns order) | Initial `.headline` in a fixed 52 pt circle → `@ScaledMetric(relativeTo: .headline)` circle, capped 96 | Done |
| Scratch-card prizes (motion r2 games) | `NativeR2/Motion/MotionR2Games.swift` | ✓ | Three tiles fixed 96 pt high clipped wrapped `.headline` prizes at AX sizes → min 96 pt, grows with text (`fixedSize` vertical), prize scales to 0.7 before wrapping | Done |
| City dice (`pages/roam` city game) | `DesignSystem/CYCityBoard.swift` (`CYCityDie`) | ✓ | Non-pip value / em dash `.dataXL` in a 56 pt die → one line, scales to 0.4 instead of clipping | Done |
| Onboarding long-press GO | `DesignSystem/CYOnboarding.swift` | ✓ | "GO" `.cardTitle` in a 52 pt circle → one line, scales to 0.5 at AX sizes | Done |
| `pages/play` seat lobby (invited / transferable seats) | `JourneyLandingViews.swift` | ✓ (mp-journey owns order) | Seat number `.cardTitle` in a fixed 28 pt column truncated to "…" at AX sizes for 2 digits → `minWidth: 28` | Done |
| `pages/play` report leaderboard | `JourneyReportViews.swift` | ✓ (mp-journey owns order) | Rank `.cardTitle` fixed 32 pt → `minWidth: 32` | Done |
| `pages/team` orient board ranking | `TeamOrientBoardView.swift` | ✓ (mp-activity owns order) | "#rank" fixed 32 pt → `minWidth: 32` (name column already wraps) | Done |
| `subpackageMember` orient score board | `MPGap/Member/OrientScoreGapViews.swift` | ✓ (mp-mine owns order) | Rank fixed 32 pt → `minWidth: 32` | Done |

## Run 12 (2026-11-27, half-hourly)

Merged `origin/ui/combined-r7` (46ebaf0b6, carries runs 7–11 incl. cb788fd86). Latest sweep is still build 405948d58 (read in
run 11), so the a11y sheets re-read waits for the next sweep. Not done item 3: `.fixedSize()` (both axes) scan, 23 player hits;
most are short chips, segmented pickers, switches or one-line numbers. 3 real overflows at AX sizes fixed:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club/*` club directory, Discover rows | `ClubDirectoryView.swift` (`ClubDirectoryCard`) | ✓ (mp-club owns order) | Fixed-size "Apply to join" / "Join club" button squeezed the club name to a sliver at AX sizes → row stacks (name, then button) at accessibility sizes via `AnyLayout` | Done |
| `pages/activity` registration sheet header | `RegistrationSheetView.swift` (`RegistrationPlayerSheetHeader`) | ✓ (mp-activity owns order) | Fixed-size bar title "Activity registration" pushed the ✕ off screen at AX5 → capped at `.xxxLarge` like the system inline title, plus Large Content Viewer | Done |
| `pages/coop/*` cooperation invites strip (inbox) | `IMCoopInviteStripView.swift` (header) | ✓ (mp-activity owns order) | Title + fixed-size "Invite alerts" switch + Received/Sent picker in one row → stacks at AX sizes | Done |

Fixed-width scan (`.frame(width: N)` on stacks / text, 19 player hits; the rest are icons, a 260 pt iPad sidebar, a 240 pt
share preview, progress bars and art tiles):

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/topic/*` 角色 cast rail | `CastViews.swift` (`TopicCastRow`) | ✓ (mp-publish owns order) | Column fixed 72 pt cut names to 2–3 letters at AX sizes → `@ScaledMetric(relativeTo: .footnote)` width (rail scrolls) | Done |
| `pages/play` story route cast rail | `NativeR2/Story/NR2StoryRouteSections.swift` | ✓ (mp-journey owns order) | Column fixed 64 pt → scaled `NR2CastColumn` (`relativeTo: .caption`) | Done |
| `pages/play` city-run finish leaderboard | `NativeR2/CityOrientation/CityOrientationFinishSummaryView.swift` | ✓ (mp-journey owns order) | Rank fixed 32 pt → `minWidth: 32` (same as run 11 leaderboards) | Done |

## Run 13 (2026-11-27, hourly)
Merged `origin/ui/combined-r7` (8fa84e4d3). Not done item 1: re-read the a11y sheets of sweep 8fa84e4d3 (22:11Z,
`docs/sweeps/latest/a11y-dt/sheet-en.jpg`, `sheet-zh-Hans.jpg`). `a11y-passport-ax5` now mounts the passport ✓ (20:55 note
closed); badge wall stacks one column ✓; roam chrome readable ✓. Fixed what the shots still showed:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` badge wall (`zh-Hans-a11y-badges-ax5.jpg`) | `DesignFixtures/E5bFixtures.swift` (`E5bBadgeWallFixture`) | ✓ (mp-mine owns order) | Heading beside the ring broke as "已收集 3 / 6" over two lines at AX5 → ring above heading at AX sizes (`AnyLayout`), count one token "3/6", heading trait | Done |
| `pages/member` passport actions (`en-a11y-passport-ax5.jpg`) | `PassportView.swift` (`PassportOverviewContent.action`) | ✓ (票夹 / 账户收益 / 消息, MP order) | Stacked AX capsules kept symbol-over-label (two tall lines each) → symbol leads the label on one line at AX sizes; default sizes unchanged | Done |
| `pages/roam` map chrome (`en-a11y-roam-ax5.jpg`) | `DesignFixtures/E5bFixtures.swift` (`A11yRoamAX5Fixture`) | ✓ (mp-roam owns order) | Peek showed a bare "—" as data → count "2" (P29) with a VoiceOver label; forced `.dark` removed (18:15 rule), title `textPrimary` so it reads on the light and dark map | Done |

Not done item 2 (fixed-width rails at AX5):

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/template/index` 精选 banner rail | `DiscoveryHomeView.swift` (`DiscoveryHomeBannerCard`) | ✓ (mp-publish owns order) | 260 pt tile + `lineLimit(2)` cut captions to 2–3 words at AX sizes → 300 pt and 4 lines at AX sizes; VoiceOver label = the highlight's own caption (was always "Open highlight n") | Done |
| (scan) other horizontal rails with fixed widths ≥ 120 pt | `DiscoveryTemplateDetailView` mosaic, `JourneyLandingViews` share render, `CYAlbum`, `CYShareCard`, `ClubChannelMessagingView` iPad sidebar | — | Image-only tiles, off-screen share renders or iPad sidebar: no text to clip; no change | Done (no fix needed) |
| `pages/templatedetail` 节点 rail | `DiscoveryTemplateDetailView.swift` (`DiscoveryTopicTemplatePreview`) | ✓ (mp-publish owns order) | 150 pt column broke node names letter by letter at AX sizes → 260 pt column at AX sizes (rail scrolls), cover follows the column | Done |
| `pages/templatedetail` image mosaic + node images | `DiscoveryTemplateDetailView.swift` | ✓ (mp-publish owns order) | VoiceOver heard "Open photo" for every tile → `accessibilityValue` "2 of 5" / "第 2 个，共 5 个" (existing `carousel.position` key) | Done |
| every MP image strip (shared gallery) | `NativeMediaGallery.swift` | ✓ | Value "1 / 5" was read as "one slash five" → `carousel.position` ("1 of 5" / "第 1 个，共 5 个") | Done |

## Run 14 (2026-11-27, half-hourly)
Merged `origin/ui/combined-r7` (a2baf94fa). Sweep index is still build 8fa84e4d3, so Not done item 1 (re-read sheets) waits.
Not done item 2: VoiceOver "n / N" values read as "slash" on player screens.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| review photo strip (retained images) | `RetainedPublicReviewImages.swift` | ✓ | "1 / 9" → `carousel.position` ("1 of 9" / "第 1 个，共 9 个") | Done |
| project draft story preview chapter picker | `ProjectDraftStoryPreviewView.swift` | ✓ (mp-publish owns order) | chapter "2 / 5" → `carousel.position` | Done |
| object card rotation frames | `ObjectCardViews.swift` | ✓ | frame "3 / 8" → `carousel.position` | Done |
| `playkit` question tries left (还能错) | `PlayKitQuestionForms.swift` | ✓ (mp-journey owns order) | "2 / 3" → new `a11y.value.ofTotal` ("2 of 3" / "2，共 3") | Done |
| character sheet attribute row | `CharacterSheetDetailView.swift` | ✓ | "7 / 10, level" → `a11y.value.ofTotal` + level | Done |
| group poll result bar | `GroupPollViews.swift` | ✓ (mp-club owns order) | votes "4 / 12" → `a11y.value.ofTotal` | Done |
| bundle review compose character counter | `BundleReviewComposeView.swift` | ✓ | "12/500" read as "twelve slash five hundred" → "12 of 500 characters" / "已输入 12 字，最多 500 字" | Done |

## Run 15 (2026-11-27, hourly)
Merged `origin/ui/combined-r7`. Not done item 1: re-read the a11y sheets of sweep **b3b03703a** (23:07Z, contains run 13).
`en-a11y-passport-ax5.jpg`: action capsules are symbol + label on one line at AX5 ✓, "3 of 12" stamps ✓.
`en-a11y-badges-ax5.jpg`: ring above the "3 of 6 collected" heading ✓, one-column wall ✓, localized date ✓.
`en-a11y-roam-ax5.jpg`: still wrong → fixed below.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/roam/index` collapsed sheet (`en-a11y-roam-ax5.jpg`) | `DesignFixtures/E5bFixtures.swift` (`A11yRoamAX5Fixture`) | ✓ (mp-roam owns order) | Title was `textPrimary` (black) on the black map panel in light mode (invisible) and "2" grey on black (< 3:1) → same `.regularMaterial` line + `.primary` foregrounds + chevron as the real `RoamBrowserView.peekLine` | Done |

Not done item 2: VoiceOver values built as `"\(a) / \(b)"` (read "slash" / "斜杠"). New catalog key
`a11y.value.characters` ("12 of 500 characters" / "已输入 12 字，最多 500 字"); positions use `carousel.position`, progress `a11y.value.ofTotal`.

| MP page / surface | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| image viewers (shared gallery, club post images, profile media ×2, album photo removal) | `NativeMediaGallery.swift:100`, `ClubPostImageGallery.swift:202`, `ProfileCurrentMediaPreview.swift:107,331`, `ProjectAlbumPhotoRemovalButton.swift:78` | ✓ | position "2 / 5" → `carousel.position` | Done |
| progress fractions (free-explore ring, journey discoveries, advanced team, explore completion, review photos) | `FreeExplorationViews.swift:157`, `JourneyNarrativeView.swift:112`, `PlayAdvancedTeamViews.swift:13`, `ExploreCompletionView.swift:155`, `ContextualReviewComposer.swift:118` | ✓ | → `a11y.value.ofTotal` | Done |
| character counters (playkit note + short message, trust report, creator text field + rehearsal, orient/report appeals ×3, object-card rename, player content ×2, stamp slip caption, member report, contextual review, journey review) | `PlayKitPersonalForms.swift`, `CommunityTrustPlayerViews.swift`, `TemplateCreatorConfigurationView.swift`, `TemplateCreatorRehearsalView.swift`, `MPGap/Member/OrientScoreGapViews.swift`, `MPGap/Member/ReportAppealAndCouponSummaryViews.swift`, `MPGap/PlayRoam/ObjectCardCategoryAndRenameSheets.swift`, `MPGap/PlayerContent/PlayerContentRound2Views.swift`, `MPGap/PlayerContent/PlayerContentRound4Views.swift`, `RoamSubpageParityViews.swift`, `CommunityMemberReportSheet.swift`, `ContextualReviewComposer.swift`, `JourneyReportViews.swift` | ✓ | → `a11y.value.characters` | Done |
| badge wall ring (zh) | `ObjectBadgeWallParityViews.swift:57` | ✓ (mp-mine owns order) | "已点亮 3 / 6 枚徽章" → "已点亮 3 枚徽章，共 6 枚" | Done |

## Run 16 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7` (793c3190b). Sweep 23:37Z (build 793c3190b) a11y sheets read: build predates run 15 (d926759a1 not
an ancestor), so `a11y-roam-ax5` still shows the black panel; re-read stays open. Badge wall ring-above-heading ✓, passport capsules ✓.
Not done item 2 (VoiceOver slash scan, rest): types checked against Core contracts; integer pairs → `a11y.value.ofTotal`.

| MP page / surface | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` attributes (AXP progress, today / soft cap) | `MemberAttributesSection.swift:68,74` | ✓ (mp-mine owns order) | "120 / 500" → "120 of 500" / "120，共 500" | Done |
| Home return-account row | `HomeReturnSection.swift:23`, `NativeHomeReturnSection.swift:28` | ✓ (mp-home owns order) | same (Int64 pair) | Done |
| Club channel progress meter + team rows | `NativeChannelProgressBoardView.swift:327`, `NativeChannelProgressEntry.swift:150` | ✓ (mp-club owns order) | same | Done |
| `pages/play` lead sheet arrived / play lead arrived | `PlayToolsAndLeadSheetView.swift:264`, `PlayExperienceView.swift:1986` | ✓ (mp-journey owns order) | same | Done |
| `pages/topic` route progress | `TopicRouteMapAndTeamsSection.swift:45` | ✓ (mp-publish owns order) | same | Done |
| Creator rehearsal hotspots, rule-step count, editor add-row limit, prefab check score / DC | `TemplateCreatorRehearsalView.swift:117`, `TemplateAuthoringRuleFields.swift:58`, `EditorKitLists.swift:135`, `PlayPrefabRuntimeView.swift:50` | ✓ | same | Done |

## Run 17 (2026-11-28, hourly)
Merged `origin/ui/combined-r7`. Not done item 1: sweep **283dd3b52** (00:10Z, contains d926759a1) a11y sheets read.
`en-a11y-roam-ax5.jpg` / `zh-Hans-a11y-roam-ax5.jpg`: peek line "Nearby activities 2 ^" / "附近活动 2 ^" now reads on a
material bar above the panel at AX5 ✓ (two lines in en, one in zh, chevron visible). Closed.
Not done item 2 (slash scan leftovers): types verified in Core (`BallShake.hits/goal`, `owner.finalUsed/capacity`,
`NearbyTeamMapPin.memberCount/capacity`, walk `todaySteps/goal` all `Int`).

| MP page / surface | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `playkit` ball-shake sensor board (hits / goal) | `PlayKitSensorChallengeView.swift:139` | ✓ (mp-journey owns order) | "3 / 10" → `a11y.value.ofTotal` | Done |
| `pages/play` gameplay backpack capacity | `PlayRuntimeGapViews.swift:397` | ✓ (mp-journey owns order) | same | Done |
| `subpackageRoam` nearby teams sheet (members / capacity) | `MPGap/PlayRoam/NearbyAndHistoryGapViews.swift:91` | ✓ (mp-roam owns order) | "3/6" → `a11y.value.ofTotal`; literal no longer a catalog key (`Text(verbatim:)`) | Done |
| free-explore bundle booking step header (选章节 → 选商家 → 定时间) | `FreeExploreBundleLaunchView.swift:157` | ✓ (mp-activity owns order) | "1/3 · Chapter" → "1 of 3, Chapter" | Done |
| `playkit` walk challenge steps + percent | `PlayKitDecisionProgressViews.swift:122` | ✓ (mp-journey owns order) | "4,000 / 6,000 · 66%" → "4000 of 6000, 66%" | Done |

Home tab root code read (`pages/index/index` → `HomeFeedView.swift`): rail cards are one button element with a spoken
label (`pageTemplateGroupedCard(label:traits: .isButton)`, :386), each rail is a labelled container (:318), place row
is a separate 44 pt link with an "Open in Maps" action, 即将上线 countdown is plain text under the card. No change needed.

## Run 18 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7` (f8574edab). Coordinator 00:50 sweep (build f8574edab, roam + a11y-dt zh-Hans) finding for this lane first.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/roam/index` "附近活动" panel over the map (`zh-Hans-a11y-roam-ax5.jpg`, 00:50) + every `CYMapScaffold` / `CYRoamNearbySheet` map screen (nearby teams, play session map, density map) | `DesignSystem/CYMapChrome.swift` (`cyMapPanelColor`, grabber), `DesignSystem/CYRoamKit.swift`, `RoamBrowserView.swift` (map-mode list) | ✓ (mp-roam owns order) | Panel fill `Color.black` → system `.regularMaterial` (follows light / dark like the map, as `RoamMapHomePanel` already does with the system background); panel content already uses semantic colors, so it was dark text on black in light mode before. Grabber white 0.3–0.5 (invisible on a light sheet) → `.tertiary`; panel shadow 0.4 → 0.18 | Done (next sweep: `a11y-roam-ax5`) |
| `subpackageRoam` 集章册 cover (stamp album, not-done ring row) | `RoamStampViews.swift` (`RoamStampAlbumCover`), `DesignSystem/CYAlbum.swift` (`CYAlbumProgressRing`), `CYCollectible.swift` (`CYCountRing`) | ✓ (mp-roam owns order) | Ring numerals sized from the ring (which grows 1.4x / 1.6x at AX sizes): fine. Album cover put the 123 pt AX ring beside a `.display` title in one HStack → `AnyLayout` VStack at AX sizes (ring above title, same order); ring VoiceOver-hidden because the sentence under the title is the same text (was read twice). Badge wall header already `ViewThatFits`, `CYCountRing` hidden with the heading carrying the count: no change | Done |

## Run 19 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (conflict in the map panel fill: took ds-consistency's `CYColor.bgElevated` over run 18's
`.regularMaterial`, both follow the system appearance; `RoamBrowserView` background back to the plain `Color` form).
Not done item: sweep **907570051** (01:10Z) `en-a11y-roam-ax5.jpg`: the "Nearby activities 2 ^" panel is light under the
light map at AX5, black text, chevron visible ✓. Closed. `zh-Hans-a11y-passport-ax5.jpg`: 票夹 / 账户收益 / 消息 stack as full
lines, 印章 3 / 12 grid ✓. Then pages in the area without a row (largest player views first):

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageMember` cy-profile (other player's public profile) | `SocialPublicProfileView.swift` (identity head, 关注 / 发消息 row) | ✓ (mp-mine owns order) | Identity head avatar + name `HStack` → `AnyLayout` VStack at AX sizes (name under the 64 pt avatar, Contacts card); 关注 / 发消息 pills stacked full width at AX sizes (same order) instead of two truncated halves. Counters already wrap + combine | Done |
| `pages/topic/index` no-cover hero | `TopicDetailView.swift:294` | ✓ (mp-publish owns order) | Hero intro 1 → 3 lines at AX sizes (one line stays the MP look at regular sizes) | Done |
| `subpackageMember` 我的订单 (order card meta) | `ProfileOrdersView.swift` (`ProfileOrderRow.meta`) | ✓ (mp-mine owns order) | MP time / address icons fixed 16 pt → `@ScaledMetric(relativeTo: .subheadline)` so they keep pace with the text; footer AX stacking already present | Done |
| `pages/activity` detail, `pages/club` detail | `ActivityDetailView.swift`, `ClubDetailView.swift` | ✓ | Audit: no fixed frames, raw sizes, tap gestures or 1-line limits. No change | Done |
| `pages/publish/activity` 选择时间段 row | `PublishingModesViews.swift` (`ActivityPublishingView`) | ✓ (mp-publish owns order) | MP `icon_date3` fixed 12 pt → `@ScaledMetric(relativeTo: .body)` | Done |
| `subpackageTools` monthly recap week bars | `RoamPassportToolsViews.swift` (`RoamRecapWeekChart`) | ✓ (mp-roam owns order) | Non-max bars `.secondary.opacity(0.4)` (≈ 1.6:1) → `.secondary` (≥ 3:1 non-text contrast); each bar keeps its spoken week + count. Prev / next month chevrons already 44 pt | Done |
| `subpackageRoam` passport tiles, `pages/roam` home intro rows | `RoamHomeTabsView.swift` | ✓ | Audit: 36 pt list-row icons (Settings-style, not text), entry covers decorative. No change | Done |
| Reward pledge, wallet commerce, pass membership, profile edit | `RewardPledgeViews.swift`, `WalletCommerceViews.swift`, `PassMembershipViews.swift`, `ProfileEditView.swift` | ✓ | Audit: system Form / List rows, no fixed text frames, raw sizes or tap gestures. No change | Done |
| Chapter story artwork zoom | `ChapterStoryView.swift` | ✓ (mp-journey owns order) | Audit: double-tap zoom animates with `CYMotion.reduced`; image has its alt text; Close in the toolbar. No change | Done |

## Run 20 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7` (a32387e9b): map panel conflict → took mp-roam's follows-appearance panel, kept the grabber
`tertiaryLabel` in both modes (the panel is never black now, a white 50 % grabber vanished on the light `bgElevated` fill).
Sweep **a32387e9b** (01:40Z) a11y sheets read: `en/zh-Hans-a11y-badges-ax5` badge rows stack, localized date ✓;
`a11y-passport-ax5` 票夹 / 账户收益 / 消息 full-width lines, 印章 grid ✓; `a11y-roam-ax5` "Nearby activities 2 ^" panel
light under the light map, wraps at AX5 ✓. No open coordinator finding. Then Not done pages:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/publishkit` project editor | `ProjectEditView.swift:607-609` | ✓ (mp-publish owns order) | Chapter / ticket insert-delete and canvas changes animated with `.default` regardless of Reduce Motion → `EditorKitMotion.move(reduceMotion:)` (spring; cross-fade under Reduce Motion), same as the editor's explicit moves | Done |
| `pages/template` authoring outline | `TemplateAuthoringView.swift` (`jump(to:)`) | ✓ (mp-publish owns order) | Outline / first-error jump scroll animated always → no animation under Reduce Motion | Done |
| `subpackageJourney` 已完成 (mycanyu history) | `PlayerJourneyViews.swift` (`CompletedPlayHistoryView`) | ✓ (mp-journey owns order) | Progress "3 / 5" read "3 slash 5" → `a11y.value.ofTotal` ("3 of 5" / "第 3 项，共 5 项" key from run 15); unknown count keeps "— / N". Rule figure 36 pt decorative, hidden | Done |
| Mod install, passport private tools, cooperation contextual | `ModInstallationView.swift`, `RoamPassportPrivateToolsViews.swift`, `CooperationContextualViews.swift` | ✓ | Audit: system List / Form rows, no raw sizes, fixed text frames, tap gestures, 1-line limits or unguarded animations. No change | Done |
| `subpackageJourney` profile question (MP `pf__count`) | `NativeR2/Games/NativeGameAnswerKits.swift:623` | ✓ (mp-journey owns order) | Counter "12 / 200" read "slash" → `a11y.value.characters` ("12 of 200 characters"), same key as `PlayKitPersonalForms`. Camera placeholder 120 × 90 decorative, hidden | Done |
| `pages/mylike` rows, search map explorer, roam item detail | `PlayerGapViews.swift`, `SearchMapExplorerView.swift`, `RoamItemDetailView.swift` | ✓ | Audit: 56 pt cover decorative + hidden, name wraps; no raw sizes, tap gestures or 1-line limits. No change | Done |
| Native game kits C (true/false, jigsaw, scratch, compare, accusation) | `NativeR2/Games/NativeGameKitsC.swift` | ✓ (mp-journey owns order) | Audit: options are Buttons with `.isSelected`, jigsaw tiles labelled with piece + position, swaps / reveals / suspect push gated on Reduce Motion (opacity fallback). No change | Done |

## Run 21 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (41374363f): `CYMapChrome.swift` conflict → took combined-r7's version as-is (coordinator
02:05: map panel settled, this lane no longer edits `CYMapChrome.swift` / the Roam panel). Sweep index still 41374363f with the
same a11y fixtures read in run 20 (passport / badges / roam AX5 clean), no open coordinator finding. Pages without a row:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` 创建你自己的俱乐部 / 管理 entry (club tab, club detail manage tab) | `ClubOperationsViews.swift` (`ClubOperationsEntryButton`) | ✓ (mp-club owns order) | Label `.lineLimit(1)` at every size → no limit at AX sizes (the club tab already stacks the prompt and button there), so "Create a club" / 创建俱乐部 wraps instead of truncating in the detail list row | Done |
| `pages/club/create` 俱乐部方向 (pick up to 3) | `ClubOperationsViews.swift` (`checkRow`) | ✓ (mp-club owns order) | MP direction icon fixed 22 pt → `@ScaledMetric(relativeTo: .body)`; row already a Button with `.isSelected` and a hidden checkmark | Done |
| `subpackagePass` pass market cards + seal, club topic sheet, IM location picker | `PassMarketViews.swift`, `ClubGovernanceViews.swift:1634`, `IMExpandedViews.swift:961` | ✓ | Audit: price stacks at AX sizes, 44 pt seal / logo decorative or labelled; map tap has the "use map center" button alternative. No change | Done |
| Club governance command form, bundle commerce, channel management, external game import, publisher lifecycle, series schedule editor | `ClubGovernanceCommandForm.swift`, `BundleCommerceMount.swift`, `NativeChannelManagementViews.swift`, `ExternalGameImportView.swift`, `PublisherLifecycleViews.swift`, `ClubSeriesScheduleEditor.swift` | ✓ | Audit: system Form / List rows; only zero-size anchors and 44 pt / 24 pt icon frames; no raw sizes or 1-line limits. No change | Done |
| Timed game clock, exploration export file row, club post image row, parity kit glow | `NativeR2/Games/NativeGameTimedKit.swift:209`, `RoamExplorationExportView.swift:351`, `ClubPostImagePicker.swift:321`, `MPParityKit.swift:355` | ✓ | Audit: clock digits are one number (scale factor keeps it on one line, VoiceOver reads the value); file name / image URL middle-truncate under a wrapping title; glow decorative. No change | Done |

## Run 22 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7` (ad55acd94), clean. Sweep index still 41374363f (a11y fixtures read in run 20, clean), no
open coordinator finding for this lane. Pages without a row (largest player views):

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` 管理 → 入会申请 list | `ClubManagementView.swift:176` | ✓ (mp-club owns order) | Handled request card slide-out `.easeOut` always → no animation under Reduce Motion | Done |
| `pages/publishkit` 发布预览 查看将提交的全部内容 | `ProjectEditDetailForms.swift:593` (`ProjectEditReviewView`) | ✓ (mp-publish owns order) | Expand/collapse `withAnimation` always → none under Reduce Motion (chevron flips, value read "expanded/collapsed") | Done |
| `subpackageJourney` free-explore store map | `NativeR2/FreeExplore/NativeFreeExploreMapView.swift:559` | ✓ (mp-journey owns order) | Camera fly to the focused store animated always → jumps under Reduce Motion (draw-on already gated) | Done |
| `pages/club` 报名名单 per-session money (owner) | `ClubEnrollmentView.swift:341` | ✓ (mp-club owns order) | Session label `.lineLimit(1)` → wraps at AX sizes | Done |
| MP reviewed page screen, UGC safety, cooperation flow editors, play-area popups, story rule editor, mod upgrade | `MPReviewedPageScreen.swift`, `UGCSafetyComponents.swift`, `CooperationFlowEditors.swift`, `PlayAreaPopupCloseSurfaces.swift`, `StoryRuleEditorView.swift`, `ModUpgradeView.swift` | ✓ | Audit: no raw sizes, tap gestures, 1-line limits or unguarded animations; ModUpgrade "a / b" facts are id pairs (not counts, read as text). No change | Done |
| `subpackageJourney` 背包 (team + theme) | `PlayTeamBackpackView.swift:72`, `PlayThemeBackpackView.swift:115,461` | ✓ (mp-journey owns order) | Value "8 / 10" read "slash" → new key `a11y.value.ofTotalText %@ %@` ("8 of 10" / "8，共 10"; values are server number strings); zero-HP recovery progress → `a11y.value.ofTotal` | Done |
| `subpackageTools` 摇球 (ball shake) board | `NativeR2/Games/NativeGameSensorKit.swift:148` | ✓ (mp-journey owns order) | Big "hits / goal" combined read "3 slash 10, hits" → label "Hits", value `a11y.value.ofTotal` | Done |
| Account publish float cards, game shell score, chance kits DC gauge, G6 / NPC chat / official event thumbs | `AccountPublishR8Mounts.swift:839`, `NativeGameShell.swift:371`, `ChanceKits.swift:350`, `G6CapabilityViews.swift`, `NPCChatDataView.swift`, `OfficialEventDetailView.swift` | ✓ | Audit: float and score count-up already gated on Reduce Motion; DC gauge has its own label; fixed thumbs decorative + hidden. No change | Done |

## Run 23 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (already up to date). Sweep **ad55acd94** (03:04Z) a11y sheets read, en + zh-Hans:
`a11y-badges-ax5` rows stack, ring and localized date ✓; `a11y-passport-ax5` 票夹 / 账户收益 / 消息 full-width, stamp grid ✓;
`a11y-roam-ax5` "Nearby activities 2 ^" wraps on the light panel, rules · Go · map fit ✓. No open coordinator finding. Pages without a row:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| Roam city board 护盾 / 升级 sheets (`subpackageJourney` city) | `CityKit/CityChallengeFlow.swift` (`CityShieldSheet`, `CityUpgradeSheet`) | ✓ (mp-roam / mp-journey own order) | Shield-on swap and failed-phase reset used springs regardless of Reduce Motion → `CYMotion.resolve(…, reduceMotion:)` (cross-fade under Reduce Motion) | Done |
| City claim checks (到达 / 拍照 checks) | `CityKit/CityClaimFlow.swift` (`CityCheckRow`) | ✓ | Status glyph (`.sectionTitle` = title3) in a fixed 28 pt slot clipped at AX sizes → `@ScaledMetric(relativeTo: .title3)` capped 56 | Done |
| `pages/playkit` 每日一签 (daily sign scratch) | `NativeR2/Games/ChoiceKits.swift` (`ChoiceDailySignKit`) | ✓ (mp-journey owns order) | Scratch reveal advanced the stage with a spring always → resolved through Reduce Motion | Done |
| Player kit header circles, sheet modal close, camera card reveal, sort kits, club ops event, payout receiver, player parity B, CYTilt | `DesignSystem/CYPlayerKit.swift`, `DesignSystem/CYSheetModal.swift`, `NativeR2/Games/CameraKits.swift`, `NativeR2/Games/NativeGameSortKits.swift`, `ClubOpsEventView.swift`, `ClubPayoutReceiverView.swift`, `PlayerParityBViews.swift`, `DesignSystem/CYTilt.swift` | ✓ | Audit: 36 / 28 / 32 pt circles sit inside 44 pt hit frames and are labelled; camera reveal is an opacity fade (the Reduce Motion fallback itself); tilt consumers (`MotionR2`, `CYFoil`, onboarding light) already gate on Reduce Motion; no 1-line limits or raw sizes. `CYTeamMemberRow` seat badge text in a 32 pt circle is fixture-only today (note for when it is mounted). No change | Done |

## Run 24 (2026-11-28, half-hourly)
Branch up to date with `origin/ui/combined-r7` (733bfb368). Sweep **733bfb368** (03:49Z) a11y sheets read, en + zh-Hans:
passport capsules full-width ✓, roam peek wraps on the light panel ✓; `a11y-badges-ax5` ring count "3/6" stayed ~23 pt under
~40 pt AX5 headings. No open coordinator finding for this lane.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/badge-wall` (fixture `a11y-badges-ax5`) | `DesignFixtures/E5bFixtures.swift` → `ObjectBadgeWallParityViews.swift` | ✓ (mp-mine owns order) | Fixture drew the fixture-only `CYCountRing`; now the shipped `CYAlbumProgressRing` (size 84, grows 1.4x at AX sizes, labelled "3 of 6 badges unlocked") so the sweep checks the real ring. Screenshot: `a11y-dt/sheet-en.jpg` tile 1 | Done |
| Stamp slam celebration (passport book tile) | `DesignSystem/CYCelebrationViews.swift` (`CYStampSlamView`) | ✓ | `.title2` book glyph in a fixed 48 pt tile overflowed at AX sizes → `@ScaledMetric(relativeTo: .title2)` capped 88 | Done |
| `subpackageJourney` route stops (play detail route list) | `DesignSystem/CYBusinessComponents.swift` (`CYRouteNodeRow`, used by `PlayExperienceView.swift:385`) | ✓ (mp-journey owns order) | Stop number / check / lock (`.caption`) in a fixed 28 pt node and 28 pt rail clipped at AX sizes → `@ScaledMetric(relativeTo: .caption)` capped 56 for node and rail | Done |
| `pages/roam` finish report (漫游总结) | `RoamFinishReportView.swift` (`bottomBar`) | ✓ (mp-roam owns order) | Share + Done half-width capsules with `lineLimit(1)` cut the labels at AX sizes → `AnyLayout` stacks them full-width at accessibility sizes (Share above the primary Done, order kept) | Done |

## Run 25 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (93bff6dcd). Sweep index still **733bfb368** (03:49Z), so the sheet re-read waits.
No open coordinator finding for this lane. Not done pages first:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| Shared components (section header, CY buttons, empty/error, unread badge, avatar) | `DesignSystem/CYDesignComponents.swift` | ✓ | Audit: header `.headline` + `.isHeader` with `ViewThatFits` stacking, system button styles, unread dot/count and avatar labelled and localized (en + zh), avatar scale capped 1.35x. No change | Done |
| Native gallery screens | `NativeGallery/NativeGalleryScreens.swift` | — | Fixture-only (mounted from `DesignFixtureRegistry` only), skipped | Skipped |
| `pages/activity` official organizer console | `OfficialOrganizerConsoleView.swift` | ✓ (mp-activity owns order) | Audit: text styles only, every action ≥ 44 pt, pause fields labelled, the n/200 counter reads a localized sentence, denied/error states `ContentUnavailableView`. No change | Done |
| Roam city board 附近 drawer (`subpackageJourney` city roam) | `CityKit/CityRoamRootView.swift` (`CityNearbyDrawer.grabber`) | ✓ (mp-roam / mp-journey own order) | VoiceOver could only toggle peek ↔ medium and heard "Expanded" for both medium and large → adjustable handle (swipe up/down steps peek → half → full, Roam map panel pattern), value names all three heights, hint added; double-tap toggle kept | Done |
| `pages/roam` territory (领地 nearby spaces) | `RoamTerritoryView.swift` (nearby card) | ✓ (mp-roam owns order) | Up to six status chips (status · tile · distance · tier · level · decay) sat in one HStack and ran off the card in English / at AX sizes → `ClubR1WrapLayout` wraps them; Claim · Check in · Deed card row → `AnyLayout` VStack at accessibility sizes (same order) | Done |

## Run 26 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7`. Sweep **13a6690eb** (04:46Z, contains runs 24-25) a11y sheets read, en + zh-Hans:
`a11y-badges-ax5` ring now the shipped `CYAlbumProgressRing` at ~118 pt (grew 1.4x) ✓; `a11y-passport-ax5` capsules
full-width, "Ticket wallet" wraps inside its capsule ✓; `a11y-roam-ax5` peek "Nearby activities 2" wraps on the light
panel ✓. No open coordinator finding for this lane. Not done pages:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| Shared tabs (项目/推文/成就/关于 etc.) | `DesignSystem/CYTabs.swift` | ✓ | Audit: system segmented `Picker` with `cyAdaptiveSegmented` (menu when a segment would truncate in en / AX sizes), badge read as "Title n". No change | Done |
| `pages/club` detail join / apply bar | `ClubActionPanel.swift` (inline + floating bar) | ✓ (mp-club owns order) | Settled 待审核 / 已加入 status painted its text `.orange` / `.green` (~2:1 on the bar) → text primary, only the glyph tinted (both placements) | Done |
| `pages/coop/list` invitation cards | `CooperationBrowserView.swift` | ✓ (mp-activity owns order) | Status chip + Spacer + "From X" squeezed one line at AX sizes, 拒绝 / 接受合作 pair side by side → `axStack` (`AnyLayout`) stacks both leading at accessibility sizes, same order | Done |
| `pages/play` orienteering score timeline | `OrientScoreView.swift` | ✓ (mp-journey owns order) | 申诉中 footnote in `.orange` (~2:1) → secondary text with an orange hourglass glyph; VoiceOver label unchanged | Done |
| `subpackageMember` participant form | `ParticipantFormView.swift` | ✓ | Audit: system `Form`, required marker hidden with a spoken hint, readback row wraps. No change | Done |
| Search links / template lanes | `GlobalSearchLinksAndTemplates.swift` | — | Data / routing only, no UI | Skipped |
| Status text contrast batch (activity countdown, 免费 price, club lead picker, payout receiver, media review state, channel onboarding 必填, organizer console applied, roam official paused) | `ParticipationParityViews.swift:74`, `ActivityPresentationComponents.swift:88`, `ClubSeriesLeadPicker.swift:105`, `ClubPayoutReceiverView.swift:152`, `SettingsPrivacyLocationView.swift:287-289`, `NativeChannelOnboardingView.swift:183`, `OfficialOrganizerConsoleView.swift:293`, `RoamOfficialArrivalSection.swift:105-107` | ✓ (owning lanes keep order) | System `.orange` / `.green` / `.red` text (~2:1 to 3.5:1 on white) → design-system `CYColor.warningText` / `successText` / `dangerText` (light `#96610A` / `#0B7A57`, ≥ 4.5:1; dark variants legible) | Done |
| `pages/activity` detail reviews + club event payment notice + search map offline | `ActivityReviewsSection.swift:88`, `SearchMapOfflineBanner.swift:67` | ✓ | Review stars VoiceOver read "4 slash 5" → `a11y.value.ofTotal` ("4 of 5" / "4，共 5"); orange notice / "still offline" text → `CYColor.warningText` | Done |

## Run 27 (2026-11-28, hourly)
Merged `origin/ui/combined-r7`. Sweep **a4142df0d** (05:15Z; predates run 26) a11y sheets read, en: `a11y-badges-ax5` ring
"3/6" + Collected / Locked rows stack, localized date ✓; `a11y-passport-ax5` Ticket wallet / Earnings / Messages full-width,
stamp grid ✓; `a11y-roam-ax5` "Nearby activities 2" wraps on the light panel, i · Go · map fit ✓. No open coordinator finding.
Not done list (multi-line status text contrast):

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` 活动运营 occurrences / series, club tab quota, governance series receipt, topic card 剧情就绪, settlement unverified | `ClubOpsEventView.swift:432,436,438,477,565`, `ClubTabParityViews.swift:50`, `ClubGovernanceCommandForm.swift:432`, `ClubTopicDetailRows.swift:185`, `ClubOpsSettlementViews.swift:26` | ✓ (mp-club owns order) | Label text + glyph in system `.orange` / `.green` / `.red` (~2:1 to 3.5:1 on white) → `CYColor.warningText` / `successText` / `dangerText` (≥ 4.5:1 light, legible dark) | Done |
| `pages/topic` owner review 审核中, `pages/publishkit` condition author / atmosphere / node play saved / context publish result, channel progress privacy | `TopicXcxSections.swift:107`, `NativeConditionAuthorView.swift:51,75`, `ProjectChapterAtmosphereFields.swift:138`, `TemplateAuthoringView.swift:379`, `PublishingContextHandoffViews.swift:171,206`, `NativeChannelProgressPrivacyView.swift:93,144` | ✓ (mp-publish / mp-club own order) | Same token swap (warning / success text) | Done |
| `pages/index` search tab disabled reason, reward ledger reversal line | `HomeSearchTabParityViews.swift:1578`, `EnvironmentBranchAndRewardLedgerSectionView.swift:244` | ✓ | Same token swap (warning text) | Done |
| Status text contrast sweep, 83 lines in 56 player files (team, club home/detail/directory, IM voice, square card lifecycle + upcoming kicker, publish AI / pricing, playkit games, free explore, roam POI, social, creator studio …) | AccountPublishR8Mounts, ChoiceKits, ClubContextualViews, ClubDetailView, ClubDirectoryView, ClubHomeView, ClubLeadProgressView, ClubProjectLaunchView, ClubSessionQuickStartView, CreatorContentViews, CreatorMaintenanceViews, CreatorPostGameOutcomeView, DiscoveryTemplateDetailParitySections, GroupPollOriginalResultView, IMDriftEntries, IMVoiceViews, MemberTemplateDetailView, NativeAttributeAuthorViews, NativeBlacklistView, NativeChannelChainView, NativeFreeExploreArrivalSheet, NativeFreeExploreMapView, NativeFriendMetadataView, NativeGameAnswerKits, NativeGameKitsB, NativeGameSensorKit, NativeGameTimedKit, NativeMotionReminderViews, NativeStampCaptureView, NativeWebhookManagementEntry, OfficialEventComponents, OfficialOrganizerConsoleView, PlayKitPersonalForms, ProfileComplaintPreparationView, ProfileOrdersView, PublisherLifecycleViews, PublishingAIDraftSheet, PublishingAIQuotaSection, RegistrationSheetView, RoamOfficialArrivalSection, RoamPOIActions, SocialActionViews, SocialInviteHistoryView, SquarePostLocalMediaPresentation, SquareXcxPostCard, TeamHomeView, TeamPageParityViews, TeamReformFlowViews, TeamSeatFactsViews, TemplateAdditionalSampleBrowserView, TemplateAdoptionViews, TemplateLegacyQuestionRehearsalView, TopicPublicationViews, TopicXcxSections, WithdrawalSupportContactView, WorkshopCreatorPendingView | ✓ (owning lanes keep order) | Scripted pass: every `Text` / `Label` (same line or the next modifier line) coloured with system `.orange` / `.yellow` / `.green` → `CYColor.warningText` / `successText` (≥ 4.5:1 light, legible dark). Glyph-only hits (an `Image` on the line or the line before, large result symbols) left as they are (non-text 3:1 holds) | Done |
| `pages/club` 入群欢迎语 editor (owner) | `ClubWelcomeNoteEditor.swift:71` | ✓ (mp-club owns order) | Over-limit counter `.red` → `CYColor.dangerText`; VoiceOver read "12 slash 200" → `a11y.value.characters` ("12 of 200 characters"). Other ternary `? .green : .red` hits are internal `*SectionView` screens (out of scope) | Done |

### Run 28 (2026-11-28)
Merged `origin/ui/combined-r7` (135f87720). Sweep **7a7d2708a** (05:38Z) a11y sheets read, zh-Hans: `a11y-badges-ax5` ring 3/6 +
已收集 / 未解锁 rows stack ✓; `a11y-passport-ax5` 票夹 / 账户收益 / 消息 full-width, 印章 3/12 grid ✓; `a11y-roam-ax5` 附近活动 2 on the
light panel, i · 走起 · map fit ✓. No open coordinator finding. Not done item: `.red` text contrast.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| Error / validation / warning text on every player page (login error, club governance + ops forms, channel moderation/roles/mention, publish validation + refusal footers, square delete failed, IM voice play failed, pass refund, enrollment issue, team join code, games notices, profile save failed, shared error state …) | 187 lines in 128 player files (Merchant / Fixture / Diagnostics / Debug skipped; `WorkshopModUpgradeSheetView.swift` left: its source is sha256-pinned by `test_workshop_paid_reentry_closure`) | ✓ (layout untouched) | `.foregroundStyle(.red)` / `.foregroundColor(.red)` on text → `CYColor.dangerText` (system red #FF3B30 on white is ~3.6:1, below 4.5:1). Image-only glyph lines and ternaries left (3:1 graphics rule) | Done |
| Two-state status text (seat facts warning, report / complaint / club ops / host cancel counters, friend removal + blacklist result, channel banners, publish wizard chips, topic publication + location todos, login / auth channel issue, invoice notice, AI quota, team invite copy, game answer marks, sensor loudness, preview pager) | 37 ternaries in 29 player files (`*SectionView` readiness panels = internal diagnostics, skipped; club like heart = glyph, left) | ✓ (layout untouched) | `cond ? Color.red : …` → `CYColor.dangerText`, paired `Color.green` / `Color.orange` → `CYColor.successText` / `warningText` (system green ~2.2:1, red ~3.6:1 on white) | Done |

### Run 29 (2026-11-28)
Merged `origin/ui/combined-r7`. Sweep index still **7a7d2708a** (05:38Z, read in run 28), so the sheets re-read waits. No open
coordinator finding. Not done item: `.lineLimit(1)` in HStacks with two texts (scripted scan of player views, 15 hits; share cards,
medal stack night cells, ring numerals and live HUD numbers left: fixed-size art or a single big number).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `subpackageJourney/pages/settle` 结算 facts (分数 / 站点 / 桌面完成 / 开局) | `JourneyReportViews.swift:1089` (`JourneySettleView`) | ✓ (mp-journey owns order) | Up to four data2XL cells in one `HStack(spacing: xxxl)` clipped off both sides at AX5 → `settleFactsLayout` (`AnyLayout`): same row at standard sizes, a centred column in the same order at accessibility sizes. Level A motion untouched | Done |
| Error / unknown-result states (OWN-OPT-072 request reference, every player page that shows it) | `RequestReferenceRow.swift` | ✓ | Reference shrank to 70 % and cut to one line → wraps up to 3 lines at full size; the Copy button moves under the reference at accessibility sizes (P: stack, never shrink) | Done |
| `pages/club` post card author meta, post-ref chip | `ClubComponents.swift:437`, `MPGap/Club/ClubGapRemainingViews.swift:24` | ✓ (mp-club owns order) | "Club · time" and the picked post title were one line (truncated at AX sizes) → up to 2 lines | Done |
| `pages/topic` publisher row | `TopicXcxSections.swift:97` | ✓ (mp-publish owns order) | Publisher name one line beside fixed "posted" → up to 2 lines (outer row already stacks at AX) | Done |
| Shared status badge (reference tasks, play / journey state chips) | `QuestifyMotionComponents.swift:61` (`QuestifyStatusBadge`) | ✓ | Status words shrank to 75 % on one line → wrap to 2 lines at full size (badge already `fixedSize(vertical:)`). `.minimumScaleFactor` scan: the other 73 player hits are big numerals / ring counts / ticket codes (one number, allowed) | Done |

### Run 30 (2026-11-28)
(Twin run 29 already took the status badge; this run takes the other body / caption hits.)
Merged `origin/ui/combined-r7` (ffeef67c7). Sweep **ffeef67c7** (06:48Z) a11y sheets read, en: `a11y-badges-ax5` ring 3/6 +
Collected / Locked rows stack ✓; `a11y-passport-ax5` Ticket wallet / Earnings / Messages full-width, Stamps 3 of 12 ✓;
`a11y-roam-ax5` Nearby activities 2 wraps on the light panel, i · Go · map ✓ (runs 28-29 not yet in this build). No open
coordinator finding. Not done item: `.minimumScaleFactor` on body / caption text (74 player hits read; big numerals, avatar
monograms, share / ticket art, HUD and ring numbers left as they are).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/publishkit` project schedule start / end | `ProjectEditFlowParity.swift:48` | ✓ (mp-publish owns order) | Date shrank to 70 % in a half-width column → 2 lines, no shrink | Done |
| Story cast lines (margin speaker name) | `CastViews.swift:83` | ✓ | Caption name shrank to 80 % in the fixed margin → up to 3 lines, full size | Done |
| `pages/roam` city orientation ETA (预计 12分钟 · 14:32 到达), teams on route | `CityOrientationNavComponents.swift:57`, `CityOrientationRunView.swift:635` | ✓ (mp-roam owns order) | ETA one line shrunk to 80 % → 2 lines; teams-on-route footnote 2 lines + shrink → 3 lines, no shrink. Map panel files untouched (coordinator 02:05) | Done |
| `pages/roam` city orientation paused tag + stop cleared, platform reminder 已开放 | `CityOrientationNavComponents.swift:69,124`, `NativeMotionReminderViews.swift:254` | ✓ (mp-roam owns order) | Label text in `Color.orange` / `Color.green` (~2.2:1 to 3:1 on white) → `CYColor.warningText` / `successText`. Remaining `Color.green` / `Color.yellow` hits are glyph-only (medal, checkmark; 3:1 graphics rule) | Done |

### Run 31 (2026-11-28)
Merged `origin/ui/combined-r7`. Sweep index still **ffeef67c7** (read in run 30), so the sheets re-read waits. No open coordinator
finding. Not done item: Reduce Motion — `withAnimation` / `.animation` with `.spring` / `.bouncy` / `.snappy` (23 player hits without
"reduce" on the line read with their context).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/roam/index` map home bottom panel (detents) | `NativeR2/MapHome/RoamMapHomePanel.swift` | ✓ (mp-roam owns order) | The only file with a spring and no Reduce Motion read: drag release, VoiceOver adjust and the detent `.animation` used `.snappy` → `settle` = `CYMotion.reduced` (short ease, no overshoot) under Reduce Motion, `.snappy` otherwise. Not the settled `CYMapChrome` / `RoamBrowserView` panel (coordinator 02:05) | Done |
| Other spring hits (club welcome, free-explore pack, games HUD, night tab bar, section reveal, signature, progress ring, purchase / scan failure nudge, roam kit, onboarding, collectible, object card pile, chat send, live stat roll) | `ClubMemberWelcomeSheet`, `FreeExplorationViews`, `NativeGameHUD`, `CYNightTabBar`, `CYExploreKit`, `CYSignature`, `CYCoverArt`, `CYPurchaseMotion`, `CYRoamKit`, `CYScan`, `CYOnboarding*`, `CYCollectible`, `PlayRoamRound4Views`, `MessageActionComposer`, `RoamLiveSessionView` | ✓ | Audit: each is behind an earlier `reduceMotion` guard / else, renders its final state when Reduce Motion is on (opacity / trim forced to 1), swaps to the grid layout (object card pile), or is a colour fill / numeric roll. `.transition(.move / .slide / .asymmetric)` scan: every hit gated. No change | Done |
| `pages/club` post card 赞, channel sidebar (current channel) | `ClubCommunityViews.swift:769`, `ClubChannelMessagingView.swift:505` | ✓ (mp-club owns order) | VoiceOver selected-state scan (custom buttons whose selected state shows only by colour / glyph, no `.isSelected`): liked heart and the open channel row now add `.isSelected` (Square like already does, run 4) | Done |
| `pages/playkit` hangman (active letter cell), `pages/publishkit` wizard step bar, creator studio feedback picker | `PlayKitQuestoViews.swift:208`, `DesignSystem/CYBusinessComponents.swift:1249` (`CYPublishStatusBar`), `CreatorMaintenanceViews.swift:170` | ✓ (mp-journey / mp-publish own order) | Same: the typing cell, the current wizard step and each picked feedback row add `.isSelected`. Other hits are menus with checkmarks (system), rows with their own `accessibilityValue` (step checklist), or merchant (`MerchantRootModeSwitchBannerView`, skipped); `CYMapChrome` left (settled, coordinator 02:05) | Done |
| Hold-to-start buttons (roam GO pill, city hold) and long-press / context-menu actions | `DesignSystem/CYPlayerKit.swift:788`, `CityKit/CityHoldButton.swift:40` | ✓ | Audit: every player `.onLongPressGesture` has an `accessibilityAction` that commits (VoiceOver / Switch Control get a plain activation; city hold drops to 0 s under Reduce Motion); `.contextMenu` / `.swipeActions` are exposed to VoiceOver by the system as actions. No change | Done |

### Run 32 (2026-11-28)
Merged `origin/ui/combined-r7`. Sweep **3348aa51f** (07:26Z, contains runs 28-30) a11y sheets read: `en-a11y-badges-ax5` ring +
Collected / Locked rows wrap, `en-a11y-passport-ax5` Ticket wallet / Earnings / Messages capsules wrap in blue on tint, stamps
"3 of 12" ✓, `en-a11y-roam-ax5` Nearby activities 2 wraps on the light panel, i · Go · map ✓. No open coordinator finding.
Not done item: meaningful images with no label (scripted scan of status / verified / lock / warning / offline / muted symbols
outside `Label` icons, buttons and combined / hidden parents: 10 hits, 7 already hidden inside a labelled parent).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` channel sidebar (muted channel) | `ClubChannelMessagingView.swift:498` | ✓ (mp-club owns order) | The muted bell was the only cue that a channel is muted; VoiceOver now hears "Muted" / "免打扰" (existing `messaging.muted`) | Done |
| Offline banner (all player lists) | `DesignSystem/CYStatusOfflineBanner.swift:53` | ✓ | `wifi.slash` beside the offline message hidden (the banner already speaks its label + message) | Done |
| `pages/publishkit` wizard issue list | `DesignSystem/CYBusinessComponents.swift:1291` | ✓ (mp-publish owns order) | Issue rows (jump to step) were 32 pt tall → 44 pt target; the warning and arrow glyphs are hidden so VoiceOver reads only "Step n: message" | Done |
| `pages/city` roam root: City Monopoly stat link, Fog / Territory chips | `CityKit/CityRoamRootView.swift:257,297` | ✓ (mp-roam owns order) | 44 pt targets scan: the board link was 32 pt tall → 44; the layer chips keep their 36 pt capsule look inside a 44 pt hit area | Done |
| In-game channel entry (play HUD chat button) | `InGameChannelEntryViews.swift:155` | ✓ (mp-journey owns order) | 32 × 32 icon button → 44 × 44 hit area (`CYSpacing.minTouchTarget`), glyph size unchanged | Done |
| Stamp created, journey settle seal, ticket verified, pass verified, collectible / cover lock, in-place result, city claim step | `RoamStampCameraView`, `JourneyReportViews`, `E1TicketCard`, `CYPassVerified`, `CYCollectible`, `CYCoverArt`, `CYInPlaceResult`, `CityClaimFlow` | ✓ | Audit: each glyph is inside an `.ignore` / hidden parent whose text or label says the state. No change | Done |

### Run 33 (2026-11-28)
Merged `origin/ui/combined-r7` (70917c058). Sweep index still build 3348aa51f, so the a11y sheets re-read waits. No new
coordinator finding for this lane. Not done item: 44 pt targets, second half — buttons sized by padding only with
`.caption` / `.footnote` labels (scripted scan of player views: 10 hits; story rule editor skipped, story flow on hold; root tab
bar, roam history tools, editor save chip and puzzle tiles already reach 44).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` channel moderation banner (关闭) | `ClubChannelMessagingView.swift:287` | ✓ (mp-club owns order) | Footnote "Dismiss" text button was ~18 pt tall → 44 × 44 hit area, look unchanged. Level C | Done |
| `pages/template` detail capability rows (展开 / 收起) | `TemplateDetailXbChrome.swift:157` | ✓ (mp-publish owns order) | Expand / collapse footnote button → 44 × 44 hit area; label stays a `LocalizedStringKey`. Level B | Done |
| `pages/play` lead bar retry (网络状态暂未刷新 · 点击重试) | `MPGap/PlayRoam/PlayLeadBar.swift:11` | ✓ (mp-journey owns order) | The 8 pt bar padding sat outside the button, so only the text line was tappable → full-width 44 pt label, bar padding 2 pt (same bar height). Level A | Done |
| `pages/search` map explorer location-denied bar (打开设置) | `MPGap/PlayerContent/SearchMapExplorerGapView.swift:105` | ✓ (mp-home owns order) | Footnote "Open Settings" button → 44 pt tall hit area; bar padding 8 → 2 so the bar keeps its height. Level B | Done |
| `pages/im` co-op strip invite reminder (去设置) | `IMDriftEntries.swift:104` | ✓ (mp-mine owns order) | `.controlSize(.mini)` scan (3 player hits: two are spinners, one the switch group): the caption "Settings" link under the mini switch was ~16 pt tall → 44 pt hit area. Level C | Done |

### Run 33b (2026-11-28, twin of run 33)
Same scan, widened to `.borderless` / `.plain` buttons with small labels outside `List` / `Form` (38 hits read; whole cards / tiles,
List-row buttons and the story-flow editor left). Run 33's four rows kept as pushed; these are the extra hits.

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| Shared offline / error strips (Retry on every player list) | `DesignSystem/CYStateKit.swift:305`, `DesignSystem/CYSharedStates.swift:97,170` | ✓ | Footnote Retry ~18 pt tall → label `frame(minHeight: 44)` + `contentShape`, look unchanged. Level C | Done |
| `pages/topic` bottom bar 场次 link, `pages/square` route map card 查看主题 | `TopicXcxSections.swift:305`, `DesignSystem/CYSquareRouteMapCard.swift:54` | ✓ (mp-publish / mp-activity own order) | Footnote links → 44 pt tall hit area. Level B | Done |
| `pages/roam` official tasks stale retry | `RoamOfficialTasksView.swift:242` | ✓ (mp-roam owns order) | Retry → 44 pt tall hit area. Level B | Done |
| Welcome consent links (用户协议 / 隐私指引) | `WelcomeView.swift:195,200` | ✓ (mp-nav owns order) | Both links → 44 pt tall; stacked fallback spacing 6 → 0 (the frames already separate them). Level A | Done |

### Run 34 (2026-11-28)
Merged `origin/ui/combined-r7` (0446d1c4f). The sweep index is still build 3348aa51f, so re-reading the a11y sheets waits. No new
coordinator finding for this lane. Not done item: 44 pt targets, third part. I read all 58 player `.controlSize(.small)` hits. 47 are
`.bordered` / `.borderedProminent`: the visible bezel is the control, and a 44 pt frame would change the look, so they stay as they
are (the system small size, mostly club admin, Level C). The rest are spinners or toggles. None are borderless or plain. I also
scanned every non-toolbar `Menu` label with caption, footnote or icon-only content (9 hits): the home "More ways to play" menu and
the editor ⋯ already reach 44 pt, the club leaderboard sort is a full List row, and the form `Label` menus are List rows. One real gap:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/publishkit` project editor pending materials (编辑 / 安排章节 / 移除 / 新建章节) | `ProjectEditPendingPresentation.swift:24-55` | ✓ (mp-publish owns order) | One List row held three borderless body-text actions, so each could only be tapped on its ~22 pt text line, and at AX5 "Remove" ran off the edge. Each label is now 44 pt tall (also New chapter) inside `CYAdaptiveButtonRow`, which stacks the actions vertically at accessibility sizes. Identifiers and copy are unchanged; the pending-material contract tests pass. Level C | Done |

### Run 34b (2026-11-28, twin of run 34)
Same scan; the twin's row kept as pushed. Three icon-only menus it did not list were still under 44 pt:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/club` community post ⋯ (置顶 / 删除 / 举报) | `ClubCommunityViews.swift:814` | ✓ (mp-club owns order) | Icon-only ⋯ was 44 tall but ~20 wide, frame sat outside the `Menu` → 44 × 44 inside the label + `contentShape`. Level B | Done |
| Club posts / discussion / reviews safety shield (举报 / 屏蔽 / 联系客服) | `UGCSafetyComponents.swift:661` (`compactLabel`) | ✓ | Compact shield menu was 20 × 20 → 44 × 44 + `contentShape`, glyph size unchanged. Level B | Done |
| `pages/member` friend groups ⋯ (重命名 / 删除) | `NativeFriendMetadataView.swift:138` | ✓ (mp-mine owns order) | Borderless ⋯ glyph in a List row (~22 pt) → 44 × 44 + `contentShape`. Level C | Done |

Next item (VoiceOver grouping on player cards), started:

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/square` post card / detail header (`components/cy/post-card`) | `SquareComponents.swift:106-120,128-135` | ✓ (mp-activity owns order) | Author name, verified mark and relative time were three VoiceOver stops, and level / author / notice badges were three more. Each group is now one element (`.combine`); Follow and the avatar menu stay separate buttons. Level B | Done |

### Run 35 (2026-11-28)
Merged `origin/ui/combined-r7`. Sweep **0446d1c4f** (13:03Z, contains runs 28-32, not 33-34) a11y sheets read (`sheet-en.jpg`):
badge ring "3 of 6" + Collected / Locked rows wrap at AX5, passport Ticket wallet / Earnings / Messages stack and wrap, stamps
"3 of 12", Roam "Nearby activities 2" wraps on the light panel, i · Go · map fit ✓. No open coordinator finding.
Not done item: VoiceOver grouping on player cards (scripted scan: `*Card` / `*Row` / `*Tile` views with 3+ `Text`, no
`accessibilityElement`, no controls; 48 hits, internal `*SectionView` audit rows and club admin skipped, unused structs dropped).

| MP page | Native view file | MP sections present | Optimization applied (a11y-dt) | Status |
|---|---|---|---|---|
| `pages/square` list card | `SquareXcxPostCard.swift` | ✓ (mp-activity owns order) | Audit: the card is the label of a `NavigationLink` (`SquareBrowserView.swift:92`), so VoiceOver already reads it as one element. No change. Level B | Done |
| `pages/club` post tile / author | `ClubCommunityViews.swift:697`, `ClubPostAuthorProfile.swift` | ✓ (mp-club owns order) | Audit: count row combined, like / comments / repost / share are labelled 44 pt buttons, avatar hidden beside the name. No change. Level B | Done |
| `subpackageMember` ticket detail 权益 rows | `TicketWalletDetailView.swift` (`TicketWalletEntitlementRow`) | ✓ (mp-mine owns order) | Chapter, status, redeemed time and invalid reason were up to four VoiceOver stops per List row → one combined row (no controls inside; row identifier kept on the parent). Level B | Done |
| `pages/topic` reviews (评价) | `TopicReviewsContent.swift:93` | ✓ (mp-publish owns order) | Rating read "4 slash 5" → "4 of 5" / "4/5分" via the shared `a11y.value.ofTotal` key. Header not combined: `TopicFlowTests` queries `topic.reviews.rating.1` as its own element. Level B | Done |
| `pages/play` free explore offline / expired archive | `FreeExplorationViews.swift` (`FreeExplorationArchiveCards` locked place) | ✓ (mp-journey owns order) | Locked place name + lock chip were two stops → one combined card ("Name, Locked"). Level A | Done |
| `subpackageMember` order detail 开始 / 结束 time, `pages/activity/baoming` amount rows | `ProfileOrdersView.swift` (`ProfileOrderTicketTimeRow`), `RegistrationSheetView.swift` (`RegistrationAmountRow`) | ✓ (mp-mine / mp-activity own order) | Audit: both are `LabeledContent`, which VoiceOver already reads as one label + value; the amount keeps its `.amount` identifier for tests. No change. Level C | Done |

### Run 36 (11-28)
Merged `origin/ui/combined-r7`. Sweep index still **0446d1c4f** (read in run 33), so the sheets re-read waits. No open coordinator
finding. Not done item: VoiceOver grouping, rest of the run-35 scan.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/team` list row | `TeamHomeView.swift` (`TeamHomeRow`) | ✓ (mp-activity owns order) | Audit: the row is a `NavigationLink` label, already one element. The two "·" separators are now hidden from VoiceOver. Level C | Done |
| `pages/activity/baoming` 出行人 / 票种 choice rows | `RegistrationSheetView.swift` (`RegistrationChoiceRow`) | ✓ (mp-activity owns order) | Audit: `LabeledContent`, chevron already hidden; reads as one label + value. No change. Level C | Done |
| creator own-shelf card facts | `TemplateOwnShelfCardSection.swift` | ✓ (mp-publish owns order) | Audit: not combined. `TemplateOwnShelfFlowTests:125` reads the value text by its identifier and expects the label "0 min". No change. Level C | Done |
| "·" separator texts in player HStacks (free explore bundle, club payout receiver, notification log, journey share card, roam place card, pass card) | `FreeExploreBundleLaunchView:274`, `ClubPayoutReceiverView:516`, `NativeNotificationDeliveryLogView:38`, `JourneyReportViews:1386-1387`, `RoamMapHomePlaceCard:49,53`, `PassMembershipViews:525` | ✓ (layout untouched) | A bare "·" `Text` was its own VoiceOver stop in rows that are not combined → `.accessibilityHidden(true)`. `CYFogEngine` / `CYRoamKit` (shared kit, ds-consistency) left | Done |
| UGC report menu (举报) on club posts / comments / discussion, merchant reviews, detail toolbars | `UGCSafetyComponents.swift:576` (`UGCSafetyMenuButton`) | ✓ (owning lanes keep order) | Audit of all 11 call sites: every inline use (club post, two comment lists, discussion, merchant review) passes `compactLabel` (44 pt shield, menu label "Report or block"); the default text label is only used in `ToolbarItem`s, which the system sizes. No change. Level C | Done |
| cooperation flow partner review (评分) | `CooperationFlowEditors.swift:541` | ✓ (mp-publish owns order) | Stepper read only "Rating": the `accessibilityLabel` replaced "4 / 5" and the score was lost → `.accessibilityValue` "4 of 5" / "4/5分" (shared `a11y.value.ofTotal`). Roam goals target stepper (`RoamPassportPrivateToolsViews:826`) reads "14 exploration days", fine. Level C | Done |
| creator editor number rows (尝试次数 limit, stepper rows) | `EditorKitFields.swift` (`EditorStepper`, `EditorNumberRow`), `EditorKitCards.swift:93` | ✓ (mp-publish owns order) | Combined stepper read only "3, 3 times" with no field name → new optional `fieldLabel`: label = the row's field ("Attempt limit"), value = "3 times"; both callers pass it. Without `fieldLabel` nothing changes. Level C | Done |
| remaining player steppers (RPG skill bonus, chapter supply max, reward discard, mod Q&A attempts) | `PlayRPGComponents:164`, `TopicCreatorToolsView:312`, `PlayRuntimeGapViews:387`, `ModInstallationQaEditorView:87` | ✓ | Audit: each label names the field with its value ("Skill bonus +2", "Give up X: 1 of 3"). No change. Level C | Done |


### Run 37 (11-28)
Merged `origin/ui/combined-r7` (e9296b463). Sweep index still **0446d1c4f**, so the sheets re-read waits. No open coordinator
finding. Not done item: `Toggle` rows with a caption. Scripted scan of every player `Toggle` (Merchant / Fixture / Diagnostics
skipped): a caption inside the Toggle label is already read once with the switch (wallet cart, editor switch rows, IM invite
switch, cast sheet). Six captions sat as a sibling `Text` right under the switch and were a separate VoiceOver stop:

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/roam` record share (显示地点) | `RoamHistoryShareView.swift:150` | ✓ (mp-roam owns order) | Caption is now the switch's `accessibilityHint` and hidden as its own stop; look unchanged. Level B | Done |
| catalog / stamp share card (显示地点) | `CatalogShareCardView.swift:50` | ✓ (mp-roam owns order) | Same: hint on the switch, caption hidden. Level B | Done |
| `pages/publishkit` branch step 结束节点 | `TemplateBranchCompositionFields.swift:65` | ✓ (mp-publish owns order) | Same; the "choice hint" in the else branch is not about the switch and stays a stop. Level C | Done |
| `pages/publishkit` module switch (启用模块 + provider line) | `TemplateCreatorConfigurationView.swift:14` | ✓ (mp-publish owns order) | Same. Level C | Done |
| `pages/publishkit` initial attributes 启用 | `ProjectInitialAttributesEditor.swift:128` | ✓ (mp-publish owns order) | Same. The per-row "flag / integer" caption explains the whole row's fields, not the 可见 switch, so it stays a stop. Level C | Done |


Not done item: `Picker` / `Stepper` rows with a sibling caption (same scan, 6 hits):

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/publishkit` profile question 题型 | `TemplateProfileQuestionFields.swift:85` | ✓ (mp-publish owns order) | Caption explains the kind picker → its `accessibilityHint`, caption hidden as its own stop. Level C | Done |
| `pages/coop` topic filter (仅筛选已加载…) | `CooperationBrowserView.swift:179` | ✓ (mp-activity owns order) | Same: hint on the menu picker, caption hidden. Level C | Done |
| square report legacy hint, club topic customers count scope, follow list "not friends" note, team config defaults | `SocialActionViews.swift:82`, `ClubGovernanceViews.swift:761`, `ProfileFollowListView.swift:39`, `ProjectTeamConfigurationEditor.swift:105` | ✓ | Audit: each caption explains the whole section or list, not the picker above it, so it stays its own stop. No change | Done |


Not done item: `TextField` rows with a sibling caption. The scan found mostly character counters, and 11 of them read
"12 slash 100" / "12 斜杠 100" to VoiceOver (the run-13 slash scan covered values, not `Text(verbatim:)` counters). Format hints
(`RoamAreaPicker` lat/long, `ProjectNodeDuration`, `PublishingManagement` notices) explain the form section and stay their own stop.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| Character counters on player composers: coop invite note + flow reason, club post composer, square appeal reason, picture-choice name, pass refund reason, host cancel reason, square cloud composer, group poll question, comment length row, legacy DIY name | `CooperationContextualViews:677`, `CooperationFlowEditors:266`, `ClubCommunityViews:1056`, `SquareGovernanceViews:67`, `TemplatePictureChoiceEditor:89`, `PassMarketViews:1231`, `ActivityHostCancelView:329`, `SquareCloudComposerView:110`, `GroupPollViews:142`, `SocialActionViews:53`, `PlayKitLegacyViews:82` | ✓ (owning lanes keep order) | `.accessibilityLabel` with the shared `a11y.value.characters` key: "12 of 100 characters" / "已输入 12 字，最多 100 字". Visible text unchanged; identifiers kept. Level B/C | Done |


## Run 38 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7`. Sweep index still build 0446d1c4f, so the sheets re-read waits. Not done item 2: other
`Text(verbatim:)` "a/b" counts (not characters). Already handled and skipped: `CYStepChecklist` ring (hidden, value on the
row), `ClubBadgeArtKit` (row label), `CYAlbum` dots (page label), `PlayKitPersonalForms` step, `NativeGameKitsB`, `CameraKits`
album, `NearbyAndHistoryGapViews`. `ObjectBadgeWallParityViews` counts are strings (em dash when unknown) and stay. Internal
matrix/compliance section views are diagnostics, out of scope.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| Nearby team row, free-explore redeemed + story counts (map and archive), city lobby members, city trail team progress, team orient board, group poll option votes, team re-form invite count, play session progress | `NearbyTeamMapViews:148`, `NativeFreeExploreMapView:399/405/635`, `CityOrientationTeamLobbyView:214`, `CityOrientationNavComponents:86`, `TeamOrientBoardView:210`, `GroupPollOriginalResultView:162`, `TeamReformFlowViews:121`, `PlaySessionView:108` | ✓ (owning lanes keep order) | `.accessibilityLabel` with the shared `a11y.value.ofTotalText` key ("3 of 5" / "3，共 5") instead of "3 slash 5" / "3 斜杠 5". Visible text and identifiers unchanged. Level C | Done |

Localized `Text("\(a) / \(b)")` scan: gallery positions already use `carousel.position`. Two object-card frame counters read "slash":

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| Object card rotation frames (collection detail + play reveal) | `ObjectCardViews:188`, `PlayObjectCardRevealView:58` | ✓ | Frame counter gets `a11y.value.ofTotal` ("2 of 8" / "2，共 8"). Level C | Done |

Variable-built "a/b" strings shown through `Text(verbatim:)`. New shared helper `App/DesignSystem/CYFractionSpeech.swift`:
`CYFractionSpeech.label(_:)` reads an "a/b" or "a / b" string as `a11y.value.ofTotalText` and anything else as shown (em dash stays).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| Orient lobby team rows (classic + city), city run control-points cell, city game actions tile, business progress counter, journey rank board score | `OrientLobbyTeamsView:73`, `CityOrientationTeamLobbyView:117`, `CityOrientationRunView:475`, `CityGamePanel:221`, `CYBusinessComponents:848`, `JourneyReportViews:342` | ✓ (owning lanes keep order) | `.accessibilityLabel(CYFractionSpeech.label(…))`: "3 of 6" / "3，共 6". Visible text unchanged. Level C | Done |

| `pages/member/index` cy-profile tabs 项目/帖文/成就/关于 | `AccountView.swift:66` | ✓ (mp-mine owns order) | Audit: system `Picker` + `.cyAdaptiveSegmented()` (stacks at large type), labelled container, identifier, `.sensoryFeedback(.selection)`. No change | Done |

## Run 39 (2026-11-28, hourly)
Merged `origin/ui/combined-r7`. Sweep index still build 0446d1c4f, so the sheets re-read waits. Not done pages: ticket
wallet rows, club detail header + join at AX5.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/signup` wallet card (票夹) | `TicketWalletView.swift:404,436` (`TicketWalletRow`) | ✓ (cover → tag → title → facts kept visually) | VoiceOver: the row is one element (the non-link row was read piece by piece); the title is read first (`.accessibilitySortPriority(1)`), then tag and facts. A cancelled / expired pass was only dimmed: its status now reads as the value ("Canceled" / "已取消", existing `ticketWallet.status.*` keys). Visible card unchanged (owner rule: no status on the card). Level B | Done |
| `pages/club/detail` header role tags | `ClubDetailView.swift:818` (`statusTags`) | ✓ | 创建者/已加入/审核中 + 管理员 tags were one `HStack` that runs off the edge at AX sizes; now `AnyLayout` HStack → VStack at accessibility sizes. Level B | Done |
| `pages/club/detail` floating 加入 / 申请加入 / 等待审核 | `ClubActionPanel.swift:273` (`floatingBar`) | ✓ | Audit: system `.borderedProminent` capsule `.large`, full-width label wraps at AX5, glyph-only tint on the reward line (run 2x). Tab bar becomes a menu Picker at AX sizes. No change | Done |
| `pages/club/detail` 本团贡献榜 · 本周 rows | `ClubDetailR8Mounts.swift:460` (`rowBody`) | ✓ | Rank reads "No. 1" / "第 1 名" (existing `mp.report.rank`) instead of a bare number; at AX sizes the trailing score moves under the meta line (name and meta keep the width, meta wraps). Level B | Done |
| `subpackageMember/signup` order detail 权益 rows | `TicketWalletDetailView.swift:393` (`TicketWalletEntitlementRow`) | ✓ | Audit: AnyLayout stack at AX sizes, status glyph labelled, row combined. No change | Done |

## Run 40 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7`. **Sweep c4e43841a (15:31Z) read:** `en/zh-Hans-a11y-badges-ax5`, `-passport-ax5`, `-roam-ax5`.
Badge ring + Collected/Locked rows wrap cleanly; passport action capsules wrap to two lines at AX5 (no truncation), stamp count
speaks "3 of 12"; Roam title + i · Go · map controls and the light "Nearby activities 2" panel fit at AX5 ✓. No open coordinator
finding for this lane. Not done pages: club posts feed rows, club events tab rows.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club/detail` 帖文 feed post card (cy-post-card) | `ClubCommunityViews.swift:731` (`ClubCommunityPostTile`) | ✓ (mp-club owns order) | Author + 关注 Follow button were one HStack that squeezes the name at AX sizes → `AnyLayout` stack, Follow moves under the author. Audit (no change): action bar already stacks at AX sizes, every icon action 44 pt with a spoken name, like/comment counts as values, cross-club count row combined. Level B | Done |
| `pages/club/detail` 活动 tab summary | `ClubDetailEventsSection.swift:40` | ✓ | Bare `ProgressView()` (VoiceOver "in progress" only) → spinner with the loading words `cy.state.loading` (P10). 当前/已结束 counts are system `LabeledContent` (stacks at AX) ✓. Level B | Done |
| `pages/club/detail` 活动 cards (`.ev-*`) + calendar list | `ClubActivityListContent.swift:83` (`ClubActivityCard`) | ✓ (cover → status → name → time → 距开始 → address → category → stats kept visually) | 距开始 mm:ss line used system `.orange` text (~2:1) → `CYColor.warningText`; label + timer stack at AX sizes; VoiceOver reads the activity name first (`.accessibilitySortPriority(1)`). Stats already `ViewThatFits` H → V. Level B | Done |
| `pages/club/detail` 成员 list rows (wxml:297-298) | `ClubMembersView.swift:301` (`memberRow`) | ✓ (avatar → name + role tag → Lv.N · 加入 date) | Name + 创建者/管理员 tag were one HStack (tag squeezed beside a long name at AX sizes) → `ViewThatFits` H → V; the row is one VoiceOver element also when it is not a button (it was read as 3-4 pieces). ⋯ menu already stacks under the row at AX sizes, meta line already `ViewThatFits`. Level B | Done |

## Run 41 (2026-11-28, hourly)
Merged `origin/ui/combined-r7`. Sweep index still build c4e43841a (read in run 40), so no sheets re-read. Read
`mp-club/en-d4-channels.jpg` and `en-d4-enroll.jpg` (default text size) for the two Not done pages.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club/channel` 频道列表 rows + category header (screenshot `en-d4-channels`) | `ClubChannelMessagingView.swift:490` (`channelSidebarRow`), `:479` header | ✓ (category → channel rows with unread / @ badge, muted bell) | VoiceOver read the system `.badge` as a bare "2" and the header mention total "@2" as "at 2": each row now has a spoken value ("2 unread" / "2 条未读", "1 mention" / "N 条@提及", or "Muted" / "免打扰"); the header total reads "N mentions". Selected row keeps `.isSelected`. Level B | Done |
| `pages/club/enroll` 报名名册 ticket fraction + registrant rows (screenshot `en-d4-enroll`) | `ClubEnrollmentView.swift:449` (`capacity`), `:514` (`checkinChip`) | ✓ (team header → tickets 「n / 上限」 → registrants avatar · name · 核销状态) | 「n / 上限」 was three VoiceOver pieces ("3", "slash", "10") → one element "3 of 10" / "3，共 10" (`a11y.value.ofTotal`, typed `ViewModifier`); 「n 人」 unchanged. 已核销 / 待核销 chip text used system `.green` / `.orange` (~2:1) → `CYColor.successText` / `warningText`. Audit: row already stacks at AX sizes, team header stacks cover/text/chevron, expand state spoken. Level C | Done |

## Run 42 (2026-11-28, half-hourly)
Rebased on `origin/design/r3-a11y`. Sweep index still build c4e43841a (read in run 40). No K50 `lane-layout` receipts exist yet
(`cursor-k50-p*.md` not on any branch). No open coordinator finding.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club/channel` 消息流 message groups (screenshot `en-d4-channel-chat`) | `ClubChannelMessagingView.swift:876` (`ChannelBurstGroupCard`) | ✓ (date divider → avatar · author · role · time → reply quote → body → attachments → send state) | Author / role / time, reply quote + thread count, attachment title + subtitle and the send-state line were HStacks that squeeze at AX sizes → `AnyLayout` stacks at AX sizes. Header is one VoiceOver element with the header trait (rotor jumps author to author). "Reply" is a named VoiceOver action on every message (it was only in the long-press menu). Failed-send glyph `.red` → `CYColor.dangerText`; Retry gets a 44 pt hit area. System-author initial `.orange` → `warningText`. Level B | Done |
| `pages/club/channel` 成员与身份组 roster sheet | `ClubChannelMessagingView.swift:1068` (`ClubChannelMemberRosterSheet`) | ✓ (role sections → avatar · name · role · 已拉黑 → 有效期; admin ban list) | Name + role tag + Blocked stack at AX sizes; each member row is one VoiceOver element (swipe Block / Report / Remove / Ban stay as custom actions). Ban rows: name/type/reason combine to one element, Unban button moves under the text at AX sizes. Level C | Done |

## Run 43 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (45264c9bf). **Sweep 2fc0feb24 (17:10Z) read:** `sheet-en`, `sheet-zh-Hans` (badges / passport / roam
at AX5). Badge ring + Collected/Locked wrap, passport capsules stack, "3 of 12" stamps, roam i · Go · map + light panel fit ✓. No
open coordinator finding for this lane; no K50 `lane-layout` rows on any branch yet.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club/channel` composer bar (screenshot `mp-club/en-d4-channel-chat`) | `ClubChannelMessagingView.swift:677` (`channelComposerBar`) | ✓ (reply-to chip → rules lock / announcement note / input + send) | Message field was one line (long text scrolled out of sight at AX sizes) → `TextField(axis: .vertical)` grows 1–5 lines (1–3 at AX sizes so the transcript keeps room), send button bottom-aligned. Send glyph `.title` sat in a fixed 44×44 frame (overflowed at AX5) → `minWidth/minHeight: 44`. Reply-to chip: 2 → 4 lines at AX sizes, `Spacer(minLength: 0)` so the 44 pt cancel stays on screen, chip is a labelled container. Rules-locked and announcement notes read as one VoiceOver element. Level B | Done |
| `pages/club/channel` rules gate row | `ClubChannelMessagingView.swift:318` (`channelRulesGateRow`) | ✓ (notice → 查看公约) | "Review rules" was `.controlSize(.small)` (~28 pt tall) in the one-row layout → `.regular` in both layouts (ViewThatFits still stacks it under the notice when the row is too narrow); row is a labelled VoiceOver container. Rules sheet audit: system `List` text, `.medium`/`.large` detents (drag to large at AX5), Cancel / Accept in standard toolbar places. Level C | Done |
| `pages/club/post-compose` (cy-post-compose, club mode) | `ClubCommunityViews.swift:1058` (`ClubCommunityComposer`), `ClubPostImagePicker.swift:321` | ✓ (text → 0/300 → images → play record → 作为公告发布) | Over-limit counter was system `Color.red` (colour only) → `CYColor.dangerText` plus a spoken value "Over the character limit" / "超出字数限制". Uploaded-image rows read the raw storage reference aloud → hidden from VoiceOver (the 44 pt preview button already says "Image"; Replace / Remove 44 pt with names). Audit: editor min height `@ScaledMetric`, focused on open, Review is `.borderedProminent` in the confirmation slot. Level C | Done |
| `pages/club/post` detail + 评论 list (cy-post-card expanded, comments) | `ClubCommunityViews.swift:897` (`ClubCommunityPostDetailView`), `:1319` (`ClubCommunityCommentsView`) | ✓ (post → pending lock → comments → comment input) | Delete / Report comment was a `.subheadline` text button with no minimum height (~20 pt) → label `minHeight` 44 pt with a full content shape. Audit (no change): comment row is one VoiceOver element (name, text), report ⋯ menu labelled, comment input `axis: .vertical` 1–6 lines, empty state `ContentUnavailableView`, loading with words. Level B | Done |
| `pages/club/channel` thread sheet | — | — | Checked: the club channel has no separate thread sheet; reply / thread is the composer reply chip (above) and the per-message "Reply" VoiceOver action (run 42). No row needed | Done |

## Run 44 (2026-11-28, half-hourly)
Rebased on `origin/design/r3-a11y`, merged `origin/ui/combined-r7` (d5702393c). Latest sweep 2fc0feb24 (17:30 section: P1/P2 rows
are mp-states / mp-nav, none for this lane); no K50 `lane-layout` rows for this lane.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club/post-compose` image list + preview sheet | `ClubPostImagePicker.swift:379`, `:483` | ✓ (images → size → replace / remove) | "1080×720" read as "1080 times 720" → spoken label "1080 by 720 pixels" / "1080 × 720 像素" (`a11y.label.pixelSize`, en + zh-Hans) | Done |
| `pages/square/detail` comment row actions (赞 · 回复 · 举报 · 删除 · ⋯) | `SquareDetailView.swift` (`liveCommentRow`, `commentActionLayout`) | ✓ (MP order kept: like → reply → report → delete → ⋯ block) | `HStack(spacing: 20)` of up to five actions overflowed 375 pt at AX sizes (English "Reply Report Delete" each ~100 pt at AX5) → `AnyLayout` stacks them leading at AX sizes, same order; 44 pt targets unchanged | Done |
| `pages/square/detail` post action bar (赞 · 评论 · 收藏 · 分享) | `SquareDetailView.swift` (`postActions`, `postActionLayout`) | ✓ (MP order kept) | Four body-size icon + count labels with 28 pt gaps ran past 375 pt at AX5 → stacked leading at AX sizes; VoiceOver labels / values / selected traits unchanged | Done |
| `pages/square` post video composer preview | `SquarePostVideoViews.swift:178` | ✓ (poster → duration → size → bytes) | Same pixel-size spoken label inside the combined preview element | Done |
| `pages/club/post-detail` 评论 list (comments page) | `ClubCommunityViews.swift:1383` (`ClubCommunityCommentsView`) | ✓ (post → comments → delete / report → input + 预览) | Delete / Report 44 pt target: same fix as the twin's run 43 row (merged; kept the twin's leading alignment). Detail page comment rows: name + body one VO element, safety menu separate ✓; body wraps at AX5 ✓ | Done |
| `pages/club/post-detail` 编辑历史 (history) | `ClubCommunityViews.swift:1423` (`ClubCommunityHistoryView`) | ✓ (version → content → time → images) | Checked at AX sizes: `LabeledContent` version stacks, content + time wrap, spoken dash for empty values. No change needed | Done |
| `pages/club` post action review sheet (确认) | `ClubCommunityViews.swift:1241` (`ClubCommunityReviewView`) | ✓ (action → quoted post / comment → warning → 确认) | Action title is a VoiceOver header; quoted target keeps 3 lines at default sizes and 8 at AX sizes so the words being deleted / reported stay readable | Done |
| `pages/club` post card (cy-post-card) action rows | `ClubCommunityViews.swift:822` (`ClubCommunityPostTile`) | ✓ (赞 · 评论 · 转发 · 分享 · ⋯ → 详情 · 历史 · 安全) | "Detail" / "History" had `minHeight` outside a borderless button, so only the text line was tappable → frame + `contentShape` inside the label (44 pt). Action rows already stack at AX sizes ✓ | Done |
| `pages/club` post images in review sheet + edit history | `ClubCommunityViews.swift:1499` (`ClubCommunityReferenceCover`) | ✓ (cover → reference) | Cover is an image element "Image n"; the raw storage reference under it (a long URL / key) is hidden from VoiceOver, same as the composer in run 43 | Done |

## Run 45 (2026-11-28, hourly)
Merged `origin/ui/combined-r7` (5375df502). Latest sweep b954de71c (18:30 section: P2 rows are mp-journey / mp-club, none for this
lane); a11y-dt sheets (`a11y-dt/sheet-en.jpg`, `sheet-zh-Hans.jpg`: badges / passport / roam at AX5) stack and wrap cleanly. No K50
`lane-layout` rows for this lane. Level per OWNER RULE 3: both pages below are level B (club posts, square feed).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/club` post images → full-screen preview (wx.previewImage) | `ClubPostImageGallery.swift:201` (`ClubPostImagePreview`) | ✓ (images in post order → preview with position → previous / next → close) | Previous / Next had `minHeight: 44` outside a borderless button (only the text was tappable) → 44 pt frame + `contentShape` inside the label, full width when stacked at AX sizes; a page swipe now announces "Image 2 of 5" / "第 2 张，共 5 张" once (VoiceOver had no feedback for the silent page change) | Done |
| `pages/club` post images, thumbnail + preview load failure | `ClubPostImageGallery.swift:55`, `:114`, `:168` | ✓ (failed → 重试) | The three Retry buttons get a 44 pt hit area inside the label | Done |
| `pages/square` post video (read + play path) | `SquarePostVideoViews.swift` (`SquarePostVideoPlayerRow`) | ✓ (review state → play → player → duration) | Play row 44 pt high with the whole row tappable; after Play, VoiceOver focus moves to the new player instead of being lost with the removed button; duration "15 s" is spoken as "15 seconds" / "15秒" (`Duration` `.units(width: .wide)`), visible text unchanged | Done |
| `pages/square` post video composer preview | `SquarePostVideoViews.swift` (`SquarePostVideoComposerSection.preview`) | ✓ | Same spoken duration inside the combined preview element | Done |

## Run 46 (2026-11-28, half-hourly)
Merged `origin/ui/combined-r7`. Latest sweep is still b954de71c (18:30 section has no a11y-dt row); no Contract cleanup row
for this lane. Level per OWNER RULE 3: level B (square detail sheets, square composer). Block confirm is a system `.alert` ✓;
reply editor (`SocialActionEditorView`) already speaks its counter as "n of N characters" and states "too long" in text ✓.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/square` detail → 举报 sheet | `SquareReportView.swift:77` | ✓ (target → reason → description → review → submit → receipt) | Counter "n/2000" was a localized-key interpolation read "slash" → verbatim text + spoken "n of 2000 characters" / "已输入 n 字，最多 2000 字"; over the limit was colour-only → red line "Keep it within 2,000 characters" (new key `squareReport.descriptionTooLong`, en + zh-Hans) | Done |
| `pages/square` publish → 草稿箱 | `SquareCloudComposerView.swift:264` (drafts list) | ✓ (drafts → pick / delete → undo) | Every row read only "Continue this draft" (label override hid nickname, date, summary) → content is the label, "Continue this draft" is the hint; nickname + date stack under each other when they do not fit (AX sizes) | Done |
| `pages/square` publish → place / activity chips | `SquareCloudComposerView.swift:141` (`chip`) | ✓ | Clear buttons all read "Clear" → "Clear: <place / activity name>" | Done |
| `pages/report-mine` (举报进度 list) | `SquareReportProgressView.swift:48` | ✓ (filter chips → rows 对象 · 原因 + 阶段 / 编号 · 时间 / ETA → 加载更多 → 已经到底了) | Row head kept the stage beside target · reason at AX sizes (both columns squeezed to a few characters) → stage moves under them at accessibility sizes (`AnyLayout`, same as `SquareXcxPostCard`) | Done |
| `pages/square` publish → selected media (composer workspace) | `SquarePostLocalMediaPresentation.swift:168` (`SquarePostLocalMediaPreview`) | ✓ (choose → reading → preview / failed / expired → remove) | Result lines (image ready, video unavailable, failed, expired) appeared without focus moving, so VoiceOver heard nothing → one announcement per state change, en + zh-Hans | Done |
| `pages/square` detail → related topic | `SquareRelatedTopicView.swift:63` | ✓ | `.bordered` system button with Label, no fixed sizes — nothing to change | Done |

## Run 47 (2026-11-28, hourly)
Merged `origin/ui/combined-r7`. Latest sweep is still b954de71c (no a11y-dt row in the 13:15 / 18:30 sections); no open coordinator
finding for this lane. Level per OWNER RULE 3: square workspace = C (form), public profile = B.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/square/components/cy/post-compose` (workspace form) → 服务器草稿 rows | `SquareWorkspaceView.swift` (server drafts `ForEach`) | ✓ (#id · version → resume → history → withdraw location) | Three default buttons in one `Form` row: one tap (and the VoiceOver double-tap on the row) fired Resume, History and the Withdraw dialog together → each `.borderless` with a 44 pt label frame + `contentShape`, so each is its own target and VoiceOver element | Done |
| same → 本机草稿 rows | `SquareWorkspaceView.swift` (local drafts) | ✓ (body → pending → resume → discard) | `minHeight: 44` sat outside the borderless buttons (only the text line was tappable) → frame + `contentShape` inside the label | Done |
| same → 媒体检查 uploaded media rows | `SquareWorkspaceView.swift` (`draft.media`) | ✓ (key → proof state → remove) | Raw storage key was read aloud and repeated as the Remove hint → hidden from VoiceOver; Remove reads "Remove image n" / "移除第 n 张图片" (new key `a11y.label.removeImage`), 44 pt borderless | Done |
| same → 提及成员 chips | `SquareWorkspaceView.swift` (`policyControls`) | ✓ | "#123 −" was read "number 123 minus" → "Remove mention #123" / "移除提及 #123" (new key `a11y.label.removeMention`); visible chip unchanged | Done |
| `pages/userinfo` (cy-profile) 好友 / 关注 / 粉丝 counters | `SocialPublicProfileView.swift` (`profileCounter`) | ✓ (mp-mine owns order) | Combined element read the number first ("12, Friends") → label "Friends", value "12", like `LabeledContent` elsewhere | Done |
| `pages/userinfo` 关于 › 探索作品 + full-screen preview (wx.previewImage) | `SocialPublicProfileView.swift` (portfolio `ForEach`, `SocialProfileImagePreviewPager`) | ✓ (grid → preview → swipe → close) | Thumbnails all read "View full image" → value "n of N"; preview title "2/5" read "slash" and pages were unlabeled → each page is "Image 2 of 5" / "第 2 张，共 5 张" (new key `a11y.label.imagePosition`) and a swipe announces the new position once (same as the club gallery, run 45) | Done |
| `pages/topic/catalog` → free-explore `?topicId=` bundle catalog (store rows) | `FreeExploreTopicCatalogScreen.swift`, `MPGap/Member/MemberRound4Views.swift:47` (`FreeExploreCatalogBundleView`) | ✓ (topic name → 暂未开售 → store rows 商户 · 章节 · 每人N次 · 可用/暂不可用 → open topic) | Each store row was three VoiceOver stops → one element. Audit (no change): loading `CYLoadingStateView`, signed-out / failed `CYStateLayout` with one action, empty `ContentUnavailableView`, open-topic `.borderedProminent` `.large` full width, system text styles wrap at AX5. Level B | Done |

## Run 48 (2026-11-28, half-hourly)
Rebased on `origin/design/r3-a11y`, merged `origin/ui/combined-r7`. **Sweep 5b16a41b8 (19:44Z) read:** `a11y-dt/sheet-en.jpg`,
`sheet-zh-Hans.jpg` (badges / passport / roam at AX5): ring + Collected / Locked stack, passport capsules full width, "3 of 12"
stamps, roam i · Go · map + light "Nearby activities 2" panel ✓. No open coordinator finding and no Contract cleanup row for this
lane; no K50 `lane-layout` rows name this lane. Level per OWNER RULE 3: public profile = B.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/userinfo` (cy-profile) 好友 / 关注 / 粉丝 counters | `SocialPublicProfileView.swift` (`profileCounter`, counters `Section`) | ✓ (MP order kept) | Three equal columns left ~125 pt per label at AX5 ("Followers" / "Following" broke mid-word) → stacked in the same order at accessibility sizes (`AnyLayout`); an unknown count shows "—" but is spoken "Unknown" / "未知" (`topic.countUnknown`) instead of "dash" | Done |
| `pages/userinfo` 关于 counts (发布 / 获赞 / 粉丝 / 关注) | `SocialAccountComponents.swift` (`SocialOptionalCount`) | ✓ | Same spoken "Unknown" for an omitted count; `LabeledContent` already stacks at AX sizes | Done |
| `pages/userinfo` identity share (分享名片) | `ProfileIdentityShareSection.swift:219` | ✓ (open → preview text → disclosure → continue → system share) | Checked: system `Button` with Label in a List row (44 pt), preview is a `List` with selectable text, Close in `.cancellationAction`, `UIActivityViewController` handoff. No change needed | Done |
| `pages/userinfo` missing-param state (链接不完整) | `SocialPublicProfileView.swift:82` | ✓ (title → reason → 返回首页) | Checked: `ContentUnavailableView` with one `.borderedProminent` action, system text styles. No change needed | Done |
| social read states (loading / error / signed-out) | `SocialAccountComponents.swift` (`SocialIssueView`, `SocialReadScreen`) | ✓ | Checked: `ContentUnavailableView` + one bordered Retry, `ProgressView` with words, offline banner. No change needed | Done |
| `pages/userinfo` 举报 / 拉黑 actions (other member) | `UGCSafetyComponents.swift:847` (`UGCProfileSafetyActionsSection`) | ✓ (blocked notice → 举报用户 · 拉黑 → confirm alert → result line) | Report / Block sat side by side at AX5 (labels squeezed) → stacked full width in the same order at accessibility sizes; the "Blocked" / "Unblocked" / failed result line appeared silently → announced once for VoiceOver | Done |
| blocked notice banner (profile, posts, comments) | `UGCSafetyComponents.swift:227` (`UGCBlockedNoticeBanner`) | ✓ (notice → 解除拉黑) | Unblock was a caption text button (~18 pt tall) → 44 pt frame + `contentShape` inside the label; at accessibility sizes it moves under the notice instead of squeezing it | Done |
| 举报 sheet (profile / post / comment report) | `UGCSafetyComponents.swift` (`UGCReportSheet`) | ✓ (subject → 举报原因 → emergency hint → 补充说明 → also block → 提交 → submitted → contact support) | Reason rows overrode the label and dropped the "Urgent" chip → spoken as the value; Urgent chip moves under the reason at AX sizes; "Reason" title is a header; details field had an empty label (VoiceOver read only the placeholder) → "Additional details (optional)"; signed-out / failed / server messages and "Report submitted" replaced content silently → announced once. Level C | Done |
| ··· safety menu (post / comment / profile toolbars) | `UGCSafetyComponents.swift` (`UGCSafetyMenuButton`) | ✓ (举报 → 拉黑 / 解除拉黑 → 联系客服) | Checked: system `Menu` with labelled actions, compact shield label 44 pt, block confirm and result are system alerts (VoiceOver reads them). No change needed | Done |
| review safety footer (举报 · 拉黑 under reviewed posts / comments) | `UGCSafetyComponents.swift:783` (`UGCReviewSafetyFooter`) | ✓ (举报 → 拉黑 confirm) | Both were plain caption buttons ~16 pt tall → 44 pt frame + `contentShape` inside each label. Blocked-content gate (`UGCBlockedFilterContainer`) only swaps views — no change | Done |

## Run 49 (2026-11-28, hourly)
Fast-forwarded to `origin/ui/combined-r7` (b7285f659). **Sweep 620ee83b0 (20:16Z) read:** `a11y-dt/sheet-en.jpg`,
`sheet-zh-Hans.jpg` (badges / passport / roam at AX5): ring + Collected / Locked stack, passport capsules full width, "3 of 12"
stamps, roam i · Go · map + light "Nearby activities 2" panel ✓. No open coordinator finding for this lane; no K60 / K50
`lane-layout` rows exist yet. Level per OWNER RULE 3: public profile tabs = B, attributes / weekly points = C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/userinfo` 帖文 tab → post rows (cy-post-card) | `SquareComponents.swift:147` (`SquarePostContent`) | ✓ (head → text → media → place / club / reference → route progress → completed → 赞 · 评论) | Route progress "3 / 6" read "slash" → spoken "3 of 6" / "3，共 6" (`a11y.value.ofTotal`); an unknown like / comment count was spoken "dash" → "Likes, Unknown" / "点赞，未知" (same for comments). Shared by square feed, square detail and profile posts | Done |
| `pages/userinfo` 帖文 tab → load / refresh failure | `ProfileAuthorPostsSection.swift` (`ProfileAuthorPostsFailureAnnouncement`) | ✓ (cy-error 帖文加载失败 · 重试) | A failed read or pull-to-refresh swapped in the error row without a focus change → "Couldn't load posts" / "帖文加载失败" announced once (typed `ViewModifier`, no untyped closure). Audit: sign-in / empty `ContentUnavailableView`, loading words, Load more system button ✓ | Done |
| `pages/userinfo` 成就 tab → 本周积分 | `ProfileWeeklyPointsSection.swift` | ✓ (points → rank → refresh; loading / failed / sign-in states) | Refresh was a borderless text button ~22 pt tall inside the row VStack → 44 pt label frame + `contentShape`. States are `ContentUnavailableView` ✓ | Done |
| `pages/userinfo` 成就 tab → 成就 counts (好友) | `SocialPublicProfileView.swift` (achievements `Section`) | ✓ | Friends "—" was spoken "dash" → "Unknown" / "未知" (`topic.countUnknown`), same as the other counts (run 48) | Done |
| `pages/userinfo` 成就 tab → 城瘾六维 / 称号 | `MemberAttributesSection.swift` | ✓ (原型 → 称号 → six rows → titles 佩戴 / 卸下 → 刷新) | Archetype "—" spoken "Unknown" / "未知"; Unequip was borderless text ~22 pt → 44 pt label frame; Equip / Unequip both read just "Equip" in a list of titles → "Equip title: <name>" / "佩戴称号：<name>". Attribute rows already one sentence each ✓ | Done |
| `pages/userinfo` 成就 tab → 勋章 / 成长 / 对象卡 entries | `ProfileSelfMedalsSection.swift`, `ProfileSelfGrowthSection.swift`, `SessionObjectCardsView.swift` | ✓ | Checked: count is one element (label + value), buttons are full List rows or `minHeight: 44`, unknown mileage has a spoken label, `NavigationLink` Label rows. No change needed | Done |
| `pages/userinfo` 项目 tab (我的订单 / 我的项目) + 关于 tab (账户收益 · 投诉 / 优惠券) | `ProfileSelfOrdersSection.swift`, `ProfileSelfProjectsSection.swift`, `SessionWalletCommerceView.swift:112`, `SocialPublicProfileView.swift:542` | ✓ (MP order kept) | Checked: full-width List `Button` / `NavigationLink` Label rows, `CYEmptyState` / `ContentUnavailableView` states with one action, title + date stack in each order / project row and wrap at AX5. No change needed | Done |
| blocked-content placeholders (`UGCBlockedFilterContainer`) | `SquareDetailView.swift:128`, `SocialPublicProfileView.swift:254`; lists in `ClubCommunityViews`, `TopicReviewsContent`, `ActivityReviewsSection`, `RoamNearbyParityExtras`, `TopicXcxSections` | ✓ (MP filters blocked authors out) | Checked: only square detail and profile pass a placeholder, both `UGCBlockedNoticeBanner` (44 pt Unblock, run 48); every list passes none, so a blocked row simply leaves the list. No change needed | Done |

### Run 50 (11-28)
Merged `origin/ui/combined-r7`. Sweep index still build 620ee83b0 (no a11y sheet in it; last a11y sheet already read in run 49).
No open coordinator finding for this lane; `cursor-k50-p01.md` has no `lane-layout` row and no `cursor-k60-a*.md` exists yet.
Level per OWNER RULE 3: profile 帖文 tab = B, orders = C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/userinfo` 帖文 tab, own profile → composer prompt (cyp wxml:262-275) | `MPGap/AccountPublish/AccountPublishGapViews.swift` (`AccountGapOwnProfileComposerRow`) | ✓ (prompt → join date) | Pen icon fixed 20 pt → `@ScaledMetric` (grows with the text); row label frame `minHeight: 44` + `contentShape`; VoiceOver read only the question "Anything fun to share?" → hint "Write a post" / "写动态" (`social.editor.createPost`) | Done |
| `pages/userinfo` 帖文 tab, own profile → 俱乐部帖文 rows (wxml:277-282) | `MPGap/AccountPublish/AccountPublishR8Mounts.swift` (`OwnProfileClubPostsSection`) | ✓ (label · time → text → images; row opens the club with the post) | Header HStack (label + Spacer + date) squeezed the date at AX5 → stacks at accessibility sizes (`AnyLayout`); date `.tertiary` (below 4.5:1 on the grouped list) → `.secondary`; thumbnails 72 pt fixed → `@ScaledMetric` capped at 96 pt | Done |
| `subpackageMember/order` list (我的订单) → order card | `ProfileOrdersView.swift` (`orderListRow`, `ProfileOrderRow.footer`) | ✓ (cover → title → time → address → 实付款 / 待付款 → 取消订单 · 立即支付) | 取消订单 / 立即支付 were `.controlSize(.small)` (~28 pt) → `.large` (≥ 44 pt each), stacked at accessibility sizes; unknown amount "—" spoken "dash" → "Price unavailable" / "价格待确认" | Done |
| `subpackageMember/order` detail → hero, state notice, codes | `ProfileOrdersView.swift` (`ProfileOrderHeroSection`, `ProfileOrderStateNoticeSection`, `ProfileOrderCodeText`) | ✓ (MP order kept) | Hero unknown amount spoken "Price unavailable"; state title gets the header trait and title / tag stack at accessibility sizes; raw code "—" spoken "Unknown" / "未知" | Done |
| `subpackageMember/order` detail → 订单信息 / 时间地点 / 记录 / 支付 / 结算 / 退款与客服 | `ProfileOrdersView.swift` (`orderDetailContent`, `ProfileOrderTicketScheduleRows`, `ProfileOrderTicketTimeRow`, `ticketEntry`) | ✓ (MP order kept) | Order name row read the title twice (`.combine` + an extra value) → one label "Name" + value; ticket-schedule sub-heading gets the header trait. Checked: every other row is `LabeledContent` (stacks at AX5), ticket entry is a full-row `Button` with its wrapping footnote, lifecycle / support are `NavigationLink` Label rows | Done |

### Run 51 (11-28)
Merged `origin/ui/combined-r7` (clean). Sweep **8dccab524** (21:09Z) a11y sheets read (`sheet-en.jpg`, `sheet-zh-Hans.jpg`):
badge wall ring + Collected / Locked rows stack at AX5, passport Ticket wallet / Earnings / Messages stack one per row,
Roam "Nearby activities 2" wraps inside the light panel; no new problem. `cursor-k50-p03.md` `lane-layout` rows are copy /
placement only (mp-activity), none for this lane; no `cursor-k60-a*.md` yet. Level per OWNER RULE 3: order detail / lifecycle = C, ticket code = B.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/order` detail → 订单进度 timeline | `ProfileOrderSourceDetailSections.swift` (`ProfileOrderTimelineStepRow`) | ✓ (MP order kept) | The done / current icon is hidden from VoiceOver, so the step state was never spoken → value "Completed" / "Current" (`comp.steps.state.*`) | Done |
| `subpackageMember/order` detail → 支付信息 交易单号 | `ProfileOrderSourceDetailSections.swift`, `ProfileReadScreen.swift` (`ProfileOptionalRow.spellsOut`) | ✓ | A 28-digit WeChat transaction id was read as one huge number → `speechSpellsOutCharacters` (opt-in flag, default off for other rows) | Done |
| `subpackageMember/order` detail → 俱乐部 row | `ProfileOrderSourceDetailSections.swift` (`ProfileOrderTeamSeatClubSection.clubName`) | ✓ | Missing club name "—" spoken "dash" → "Unknown" / "未知". Checked: team / seats / follow are full List rows, footnote wraps | Done |
| `subpackageMember/order` detail → 发票 / 报名人 / 凭证 / 查看记录 / 营销同意 | `ProfileOrdersView.swift` (`ProfileOrderInvoiceSection`), `ProfileOrderRecordSection.swift`, `ProfileOrderSourceDetailSections.swift` (`ProfileOrderConsentSection`) | ✓ | Invoice number spelled out digit by digit. Checked: `LabeledContent` / `NavigationLink` Label rows stack at AX5, consent caption `textSecondary`. No other change | Done |
| `subpackageMember/order` lifecycle (订单详情 lifecycle page) | `OrderLifecycleView.swift`, `OrderCardComponents.swift` (`OrderAmountHero`) | ✓ (MP order kept) | Timeline step state spoken ("Completed" / "Not started"); a done step without time "—" spoken "Unknown"; unknown amount (hero and no-detail line) spoken "Price unavailable" / "价格待确认" (`activity.priceUnknown`), no-detail "—" and the currency caveat `.tertiary` → `.secondary` (4.5:1); order title gets the header trait | Done |
| ticket code opened from the order (`pages/play/components/scene-qr-ticket`, `subpackageRoam/citynode-code`) | `OrderPassPreviewView.swift`, `VerificationCodeView.swift` | ✓ | Countdown / remaining seconds get `.updatesFrequently` (VoiceOver re-reads the live value instead of a stale one). Checked: QR has a label, logo hidden, failure / sign-in are `ContentUnavailableView` / prominent buttons, verification preview choices carry `.isSelected` | Done |
| `subpackageMember/signup` 同伴席位 card (companion seat) | `TicketWalletCompanionCard.swift` | ✓ (title · usable until → 同伴席位 → 开始游戏) | Missing seat title "—" spoken "Unknown" / "未知". Checked: `LabeledContent` row + `NavigationLink` Label; team lookup (`TicketWalletTeamView`) rows are full-width Buttons, states are `ContentUnavailableView` | Done |
| `subpackageMember/invoice` apply (申请开票) | `InvoiceLaunchApplyView.swift` (`orderRow`, title picker) | ✓ (抬头 → orders by issuer + 全选本单位 → 开票金额 → 提交申请) | Order checkbox row: name and amount stack under the checkbox at accessibility sizes (amount was squeezed); empty checkbox ring `.tertiary` → `.secondary` (3:1 for a control); title picker checkmark hidden from VoiceOver (row already `.isSelected`) | Done |
| `subpackageMember/invoice` detail (发票详情) | `InvoiceLaunchDetailView.swift` | ✓ (state notice → 驳回原因 → 发票信息 → 包含订单 → 撤回 / 重新申请 / 联系客服) | State notice gets the header trait; invoice number and tax number spelled out character by character. Checked: `LabeledContent` rows, `CYSkeleton` loading, destructive withdraw | Done |
| `subpackageMember/invoice` 抬头 list + editor | `InvoiceLaunchTitlesView.swift`, `InvoiceLaunchTitleEditor.swift` | ✓ (titles → 新增抬头; editor type → name* → tax → 默认 → 保存) | Trash button VoiceOver label was "Delete" + name with no space ("DeleteAcme Ltd") → "Delete Acme Ltd". Checked: trash 44 pt, swipe delete, combined title row, required "*" hidden, inline error label | Done |
| `subpackageMember/invoice` history (开票记录) | `InvoiceLaunchHistoryView.swift` (`historyRow`) | ✓ (status → title → type + tax → 申请于 → issuer · N 笔 → 开票金额) | Missing title "—" spoken "Unknown" / "未知"; masked tax / individual line `.tertiary` → `.secondary` (4.5:1). Row is one combined element with a named withdraw action ✓ | Done |
| `subpackageMember/invoice` settings entry + subscription section | `SettingsInvoiceEntry.swift`, `MemberSubscriptionAndOrderInvoiceSectionView.swift` | ✓ | Entry is a `NavigationLink` row ✓; the subscription section is an internal `*SectionView` readiness panel (English diagnostics), skipped by lane rule | Skipped (internal) |
| `subpackageMember/coupon-wallet` card (优惠券) | `AccountCollectionCouponsView.swift` (`AccountCollectionCouponRow`) | ✓ (name + status → description → shop + 导航 → date foot) | Name + status badge HStack squeezed the name at AX5 → badge under the name at accessibility sizes (`AnyLayout`), same order | Done |
| `scene-qr-coupon` coupon code | `CouponCodeView.swift` | ✓ (name · 出示给商家扫码核销 → QR → N 秒后自动刷新 → 刷新) | Auto-refresh countdown `.updatesFrequently`; hidden countdown "—" spoken "Unknown" / "未知". QR has a label, Reduce Motion already drops the numeric transition ✓ | Done |

### Run 52 (11-28)
Merged `origin/ui/combined-r7` (clean). No open coordinator finding for this lane (21:30 sweep rows are mp-roam / mp-mine). Level per OWNER RULE 3: coupon detail, reward selector, points ledger = C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/coupon-wallet` detail (优惠券详情) | `AccountCollectionCouponDetailView.swift`, `AccountCollectionComponents.swift` (`AccountCollectionCouponDate`) | ✓ (card → 出示券码 → 有效期 → 导航 → 领取/使用记录 → note) | Each date row (label + day) was two VoiceOver stops → one element "Valid from, 2026-11-28". Checked: code link is a `NavigationLink` Label, 导航 has a hint, refresh labelled, info glyph hidden | Done |
| roam coupon wallet (place overview → 优惠券) | `SessionRoamCouponWalletView.swift` | ✓ (same coupon list) | Wrapper around the coupon list (rows done in run 51); stale state is `ContentUnavailableView` | Done |
| `publishkit/components/reward-selector` (选择奖励) | `RewardCouponSelector.swift` (`RewardCouponSelectorRow`) | ✓ (label + occasion → chosen coupon → chevron; sheet tabs → 不发奖励 → list) | Field row: the chosen coupon name squeezed the label at AX5 → moves under the label at accessibility sizes (`AnyLayout`), leading-aligned. Sheet rows already one button each with `.isSelected` ✓ | Done |
| `subpackageMember/points-history` (积分明细) | `WalletCommerceViews.swift` (ledger) | ✓ (month groups → rows → 已经到底了) | Day group title gets the header trait (month groups had it); balance-after "—" and the no-page "—" spoken "Unknown" / "未知" (`growth.unknownValue`). Rows already stack at AX sizes ✓ | Done |
| 积分任务 (points tasks / spend rules) | `WalletCommerceViews.swift` (`WalletPointsTasksView`, `pointsRuleRow`) | ✓ (earn rules → 积分消耗) | Unknown value / count "—" spoken "Unknown" / "未知" | Done |

### Run 53 (11-28)
Merged `origin/ui/combined-r7` (clean). Sweep c6cb00e69 a11y sheets read (`sheet-en.jpg`, `sheet-zh-Hans.jpg`): badge wall stacks at AX5, passport capsules wrap inside, roam panel light under the light map — no new finding. `subpackageMember/points-*` has only points-history in the MP (done run 52), so this run took the balance / withdrawal ledgers. Level per OWNER RULE 3: C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/tixianjilu` + `scene-member-withdraw-history` (提现记录) | `WithdrawalHistoryView.swift` (`WithdrawalHistoryRowView`, detail sheet) | ✓ (skeleton → rows 提现到银行卡 · time / amount · status → 加载更多 → 更多加载失败 · 重试; states 登录 / 无权限 / 失败 / 还没有发起提现) | Row: amount + status column squeezed the title at AX5 → goes under title + time at accessibility sizes (`AnyLayout`, same order, leading). Missing time / amount "—" spoken "Unknown" / "未知" (row and detail sheet); record number spelled out character by character + selectable. Row stays one Button element (44 pt) | Done |
| 余额流水 / 积分明细 balance hero | `WalletCommerceViews.swift` (`WalletLedgerView.balanceHero`) | ✓ (balance label → big value → unit) | Unknown balance "—" spoken "Unknown" / "未知" (hero shared by both ledgers). Checked: ledger rows already stack at AX sizes with the arrow glyph hidden, direction as value, month/day headers have the header trait | Done |
| `subpackageMember/market/membership` (城瘾30天通行证) | `PassMembershipViews.swift` (`PassMembershipView`) | ✓ (card: eyebrow · 已开通/未开通 · 有效期至 · tags + glass key → progress; 查看包含主题; plans; facts; bottom pill) | Card: the 92 pt glass key squeezed the status text at AX5 → goes under the text at accessibility sizes (`AnyLayout`, same order). Plan row: 最划算 tag moves under price + line at accessibility sizes. Inert bottom buy label `.tertiary` → `.secondary` (price readable at 4.5:1). Level B | Done |
| `subpackageMember/market/library` (通行证主题库) | `PassMembershipViews.swift` (`PassLibraryView`, `PassLibraryCardView`) | ✓ (kind tabs → cards: cover · ¥0 可玩 + city · title · kind · minutes · tags; states 加载失败 / 商家 / 未开放 / 空) | VoiceOver: the card label "View theme: title" replaced every child, so ¥0 with pass / city / kind / minutes / tags were never spoken → added as the value in MP order. AX5: the scaled cover (~250 pt) left the text a sliver → row stacks (cover 88 pt, then texts, same order), facts line stacks, title and tags no longer cut at two lines. Picker is `cyAdaptiveSegmented`; states are `ContentUnavailableView` ✓. Level B | Done |

### Run 54 (11-28)
Merged `origin/ui/combined-r7` (clean, 7 commits). No new coordinator finding for a11y-dt in the brief (last: 00:50 sheet material, closed). Level per OWNER RULE 3: C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| 提现记录 (older wallet list) | `WalletCommerceViews.swift` (`WalletWithdrawalsView`, new `WalletMaskedAccountSpeech`) | ✓ (notice → rows: title · amount · status · received · time · account → limited note; states) | Masked account `•••• 1234` was read as four bullets → VoiceOver says "Account ending in 1 2 3 4" / "尾号 1 2 3 4 的账户"; `••••` alone says "Account number hidden" / "账号已隐藏" (new keys `a11y.label.accountEnding %@`, `a11y.label.accountHidden`, en + zh-Hans). Row is already a VStack (no AX5 squeeze) | Done |
| `subpackageMember/market/pass-order` (通行证订单) | `PassMarketViews.swift` (`PassOrderDetailView`) | ✓ (head row name · sub · amount → 订单状态 → 退款进度 → 退款金额/时间 or 未通过原因 + 申请复核 → 有效期至 → 支付时间 → 订单号 复制; loading / error + 重试) | Missing amount "—" spoken "Unknown" / "未知". Checked: copy and review rows are single buttons whose combined label matches the MP aria-label; facts are `LabeledContent` (stacks at AX sizes) | Done |
| `subpackageMember/market/gift` (礼物领取) | `PassMarketViews.swift` (`PassGiftClaimView`) | ✓ (status → 领取 / 查看 / 返回) | Checked: `ContentUnavailableView`, status has `.updatesFrequently`, icon hidden, `.large` bordered buttons (44 pt), success haptic. No change | Done |
| `subpackageMember/myinvite` (我的邀请) | `SocialInviteHistoryView.swift` (`memberRow`, month header) | ✓ (hero when invitees → latest earn → month groups with month reward → rows avatar · name · dates · reward → 加载更多 / 重试; empty / signed-out / error) | Row: the reward column squeezed the name at AX5 → goes under avatar + name + dates at accessibility sizes (`AnyLayout`, same order, leading). Month header: month and its reward stack the same way. Row stays one combined NavigationLink | Done |

### Run 55 (11-28)
Merged `origin/ui/combined-r7` (60 files). Sweep 6778563ac a11y sheets read (`sheet-en.jpg`, `sheet-zh-Hans.jpg`): badge wall stacks at AX5, passport capsules wrap inside the capsule, roam panel light under the light map — no new finding; no open coordinator finding for a11y-dt in the brief. Level per OWNER RULE 3: C (unlock steps: celebration, unchanged look).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/market/passes` (通行证 list, 我的订单 tab) | `PassMarketViews.swift` (`PassMarketView.passOrders`, `catalogOrders`, new `orderColumns`) | ✓ (积分 card → chip tabs → 在售: 通行证 member row → products → 游戏主题库 / 兑换码; 订单: 通行证订单 group → catalog orders; 礼品: 送出 / 收到; skeleton / 加载失败 重试 / empty per tab) | Order rows: amount + time column squeezed the name at AX5 → goes under name + status at accessibility sizes (`AnyLayout`, same order, leading). Pass order row read as one element; missing amount "—" spoken "Unknown" / "未知". Checked: products card already stacks at AX sizes, member / library / redeem rows are full-width buttons with hidden chevrons, gift rows combine | Done |
| `subpackageMember/market/pass` (通行证 detail, unlock steps) | `PassMarketViews.swift` (`PassDetailView`, `PassUnlockStepsView`) | ✓ (pass face → facts → 包含主题 → 自用 / 送朋友 → 结算 → bottom bar; reveal steps 跳过 / 下一步 / 完成) | Unlock step title gets the header trait; the step progress bar was hidden → spoken "2 of 4" / "第 2 项，共 4 项" (`a11y.value.ofTotal`). Checked: reveal uses opacity under Reduce Motion, buttons `.large`, closed checkout rows speak their reason note | Done |
| `pages/play/utils/orient-score-view` (本局计分) | `OrientScoreView.swift` (`OrientScoreReadyContent.settlementCard`) | ✓ (head 本局计分 · phase → total → 分项 → 结算 → 人工核对 → 本场榜单 → 计分明细 → 申诉 / 争议) | Unknown settlement "—" spoken "Unknown" / "未知". Checked: total has its own spoken label, timeline rows one element with appeal state, appeal glyph carries the colour (run 17), board button 44 pt | Done |
| `subpackageMember/mycanyuinfo` (参与详情) | `ParticipationParityViews.swift` (`ParticipationDetailHeader`) | ✓ (name · countdown / dates → mode + status chips → description) | Name gets the header trait. Checked: name / schedule and the two chips already stack at accessibility sizes | Done |
| `subpackageMember/mycanyuinfo` (参与详情, stats) | `PlayerJourneyViews.swift` (`ParticipationDetailView`) | ✓ (header → info card → 自由探索权益 → 我的角色卡 → 本局计分 → 待核验 / 已核验 cells → 模板 → 规则 → bottom 开始游戏 / 取消参与 / 去修改 / 联系客服) | "3/10 people" was read "3 slash 10" → "3 of 10" / "3，共 10" (`a11y.value.ofTotalText`). Checked: list rows (`mycanyu`) already stack at AX sizes and combine, completed-play counts use `ofTotal` | Done |
| `subpackageMember/market/gift?mode=code` (兑换码) | `PassMarketViews.swift` (`PlatformCodeRedeemPage`) | ✓ (gift hero + result title → code field → 兑换 → 去玩 after success) | The result line sits above the field, away from focus → announced after 兑换 (success / invalid / expired / used / mismatch / unavailable). 兑换 keeps its name while the spinner shows. Checked: icon hidden, `.large` buttons | Done |
| `subpackageTools/anniversary` (那年今日) | `RoamPassportToolsViews.swift` (`RoamAnniversaryContent`) | ✓ (date + 换一天 → loading → rows N 年前 · title · completed → 查看当前路线 → 空 → 加载更多) | Big date "11.28" was read "eleven point two eight" → spoken "November 28" / "11月28日" (Shanghai calendar), header trait. At accessibility sizes the date picker goes under the date instead of squeezing it (`AnyLayout`). Checked: rows combine, route button labelled with the title | Done |
| `subpackageTools/monthly-recap` (月度回顾) | `RoamPassportToolsViews.swift` (`RoamMonthlyRecapContent`) | ✓ (‹ month › → share hero → kind picker → weekly bars → rows → 下一页) | Month title gets the header trait. Checked: ‹ › 44 pt with labels, week bars spoken per week (run 17), rows combine | Done |

### Run 56 (11-29)
Merged `origin/ui/combined-r7` (6498c4026). Open coordinator finding (brief, sweep 23:40, build 6778563ac, `en-a11y-badges-ax5.jpg`): "3 Unlocked / 3 Locked" counts break onto their own line under each label at AX5. Level per OWNER RULE 3: C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/badge-wall` (我的徽章, summary header) | `DesignSystem/CYCityKit.swift` (`CYCollectedLockedSummary`, new `CYTrailingCountStyle`); used by `ObjectBadgeViews.swift`, `ObjectBadgeWallParityViews.swift` | ✓ (ring → 已收集 / 未解锁 → 已点亮 → 未解锁 sections, unchanged) | Default `LabeledContent` outside a List stacked the count under its label at accessibility sizes. Now a `LabeledContentStyle` keeps the count trailing on the label's line (secondary, fixed width), long labels wrap; the summary stays one VoiceOver element "3 unlocked, 3 locked". P49 summary as one line per pair. Re-check on the next sweep's `a11y-badges-ax5` | Done |
| `subpackageTools/exploration-goals` (探索目标) | `RoamPassportPrivateToolsViews.swift` (`RoamGoalsContent`) | ✓ (error + 重试 → 以原操作重试 → selected goal: metric · state, big n / target, bar, range, 收起 / 取消此目标 → new goal: metric, stepper, period chips, start / end, 创建目标 / 先不定 → 我的目标 n 个 → rows → empty → 读取更多 → + ) | "3 / 5" (row and detail hero) was read "3 slash 5" → spoken "3 of 5 Distinct routes" / "3，共 5 不同路线数" (`a11y.value.ofTotal`); row: the state chip squeezed the count at AX5 → goes under it at accessibility sizes (`AnyLayout`, same order). Checked: row is one combined button, + labelled in the toolbar, stepper / pickers / date pickers are system, empty `CYEmptyState` with 新目标, destructive cancel confirm, success haptic on create. Level C | Done |
| `subpackageTools/exploration-export` (导出探索记录) | `RoamExplorationExportView.swift` (`RoamExportContent.progress`, file row) | ✓ (error + 重试 → range chips → 开始 / 结束（不含） → 准备导出; prepared: pct + 已读取 n / m 条 → bar → 没有记录 or file card 探索记录 · range + n 条 → 分享 / 保存到手机 or 读取下一块 → 重新选择范围) | Read count "Read 3 / 10" was spoken "3 slash 10" → "Read 3 of 10" / "已读取 3 条，共 10 条" (new key `roam.export.readCount.a11y`); at accessibility sizes the count goes under the big percent instead of squeezing it (`AnyLayout`, same order); the decorative "JSONL" file glyph is hidden (the row title + filename already say it). Checked: pickers / date pickers system, `CYPillButton` 44 pt with spoken share / save labels, empty `CYEmptyState`, reading `CYSkeleton`. Level C | Done |
| `subpackageMember/mycanyuinfo` (参与详情, bottom bar) | `PlayerJourneyViews.swift` (`ParticipationDetailView`, new `footerSecondaryActions`) | ✓ (MP `cyinfobottom` order 开始游戏 → 取消参与 → 去修改 → 联系客服 kept) | At accessibility sizes up to four full-width buttons were pinned to the bottom (about a third of the screen) → only 开始游戏 stays pinned; 取消参与 / 去修改 / 联系客服 become the last section of the list in the same order. Below AX sizes the bar is unchanged. Same identifiers (one place at a time). Level C | Done |
| `pages/play/poi-challenge` (点位挑战) | `ChallengePOIView.swift` (`ChallengePOIView`: place card, distance row, checklist, quiz, submit) | ✓ (mp-journey owns order: place → distance + 导航 → checklist + progress → photo → quiz → feedback → 提交) | Checklist bar value was the raw fraction ("0.5") → "2 of 4" (`a11y.value.ofTotal`, done of applicable steps); quiz options dropped the value that repeated the label and the "—" hint when there is no question (hint = the question); answer field no longer says "dash" when empty; verify / submit buttons dropped the "—" value and the hint that repeated the label, submit value only while submitting. Distance row: 导航 caption button got a 44 pt target and goes under the distance at accessibility sizes (`AnyLayout`). Level A (game page: look unchanged) | Done |
| `pages/play/circle` (城市圈 / circle card) | `PlayPlayerAndCircleViews.swift` (`status`, `records`) | ✓ (mp-journey owns order) | Loading / confirming line `textTertiary` → `textSecondary` (4.5:1 for body-size text); each record (name · supply · note) is one VoiceOver element; a nameless record "—" spoken "Unknown" / "未知" (`growth.unknownValue`). Checked: keyword choices are full-width 44 pt buttons with `.isSelected`, header trait on 记录. Level A (game page, look unchanged) | Done |

### Run 57 (11-29)
Merged `origin/ui/combined-r7` (7261f0bc4). Sweep index still build beb1e5567 (00:14Z), older than run 56, so the `a11y-badges-ax5` re-check waits. The participation-detail Not done item was already closed by the parallel run 56 commit 0431646bb (this run's duplicate dropped). Next page without a row. Level per OWNER RULE 3: C.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/mylike/mylike` (我的收藏) | `AccountCollectionFavoritesView.swift` (`AccountCollectionFavoriteCard`, topics tab share glyph), `TopicComponents.swift` (`TopicTotalStops`) | ✓ (tabs 帖文 / 主题 / 节点 → 推荐说明 → cards: cover, title, type, stops, place, 分享 · 取消收藏 → 没有更多 / empty, unchanged) | At accessibility sizes the fixed 64 pt thumbnail plus the 88 pt reserve for the share / unlike controls left the title about a third of the row → the thumbnail goes above the text (`AnyLayout`, same order) and the reserve drops (controls sit beside the thumbnail). Stop count stays trailing on its label's line (`CYTrailingCountStyle`) instead of stacking under it. Unknown stop count "—" is spoken with the shared unknown copy, not "dash" (all `TopicTotalStops` users). Share glyph scales with Dynamic Type inside its 44 pt minimum. Checked: card is one combined button with an open hint, share / unlike labelled 44 pt, empty `ContentUnavailableView`, posts tab unchanged | Done |

### Run 58 (11-29)
Merged `origin/ui/combined-r7`. Sweep 7261f0bc4 (00:44Z) is newer than run 56: re-read `a11y-dt/en-a11y-badges-ax5.jpg`. The counts now stay trailing (run 56 fix holds), but the labels break mid-word ("U / nlocke / d", "Lo / cked") because the summary still sits beside the ring: `ViewThatFits` never falls back to the stacked variant since the summary can always wrap. Level per OWNER RULE 3: B (badge wall).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/badge-wall` (我的徽章, header) | `ObjectBadgeWallParityViews.swift` (`ObjectBadgeWallParityHeader.summaryLayout`) | ✓ (ring → 已收集 / 未解锁 → sections, unchanged) | `ViewThatFits` replaced by an `AnyLayout` on `dynamicTypeSize.isAccessibilitySize`: at accessibility sizes the ring goes above the summary so each label + count pair gets the full row width; below AX sizes the side-by-side row is unchanged. One identifier `objects.badge.summary` (was declared in both variants). Re-check on the next sweep's `a11y-badges-ax5` | Done |
| host director console (no MP page; native `playx.director`) | `PlayDirectorView.swift` (`directorStationsAndTeamsSections`, `directorBroadcastsAndSubmissionsSections`) | n/a (sections stations → teams → roles → broadcasts → submissions → recap unchanged) | Team progress "3 / 5" was spoken "3 slash 5" → `a11y.value.ofTotal` ("3 of 5"), monospaced digits; each station / team / broadcast / submission card is one VoiceOver element instead of 3–5 separate stops. Checked: actions are system buttons in a List, text via `cyText` styles. Level C | Done |
| host director console, follow-up (same run, parallel copy) | `PlayDirectorView.swift` (readiness, roles, recap) | n/a (unchanged order) | Station readiness "3 / 5" spoken "3 of 5" / "3，共 5" (`a11y.value.ofTotal`, monospaced); a missing station / team / role / member / submission name "—" spoken "Unknown" / "未知" (new `nameText`, `growth.unknownValue`); 复制复盘 had no feedback → toast "Recap copied" / "已复制复盘". Level C | Done |
| `subpackageA/pages/myproject` 审核记录 + 申诉, `pages/play` 守卫申诉 | `PlayCreatorTailViews.swift` (`CreatorAuditSheet`, `PlayGuardAppealSection`) | ✓ (title → 审核记录 rows → 申诉状态 → note → 恢复 → attachments → 申诉 + 仅可申诉一次; guard: 已申诉 chip → state → decision / refresh, unchanged) | An unknown appeal state or image problem shows "—" (`audit-timeline.js` APPEAL_TEXT) and VoiceOver said "dash" → spoken "Unknown" / "未知" (new `tailSpokenText`). Checked: timeline rows combine, sheets have inline titles + Close and `.large` detents, retry / recover / appeal `CYPillButton` 44 pt, loading `CYLoadingStateView`, locked `CYEmptyState`. Level C | Done |

### Run 59 (11-29)
Merged `origin/ui/combined-r7`. Sweep index is build b787844f1 (01:17Z), which does not contain run 58 (78a22918d), so the `a11y-badges-ax5` re-read waits again. Next pages without a row, largest first.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/play/index` (路线地图 / route map) | `PlayRouteMapView.swift` (`map` pins, `stopLabel`) | ✓ (mp-journey owns order: explanation → current stop + 打开 → camera controls → map → stop list → refresh / back, unchanged) | Map pins spoke name + state but not the stop number shown on the pin → label now "n. name, state"; pin content capped at `accessibility2` so AX5 pins do not cover the 240 pt map (the stop list below carries the full text at any size); address / no-coordinate / use-journey meta lines `textTertiary` → `textSecondary` (4.5:1). Level A (map, look unchanged) | Done |
| `pages/index/index` feed host | `SessionHomeFeedView.swift` | n/a (composition only; mp-home owns order) | Checked: every toolbar / menu button has a text label, search animation already respects Reduce Motion, no fixed sizes or verbatim dashes. No change. Level B | Done (no change) |
| `pages/activity/official-inbox` (官方活动邀约, response card) | `OfficialActionViews.swift` (`OfficialInviteResponseActions`) | ✓ (这次操作没有完成 + 重试 → 时间窗 → 主办转交提示 → 接受 / 拒绝 / 退出 → 正在提交，请稍候 → 转交提示, unchanged) | Embedded-card 重试 was a bare borderless text button (about 20 pt high) → label gets a 44 pt min height and a full-width hit shape. Checked: review sheet uses text styles, headers have the header trait, busy line `.updatesFrequently`, window `LabeledContent` stacks at AX sizes. Level C | Done |
| IM friends (no MP page; native 好友) | `NativeFriendHomeView.swift` (`row`, invite card, group headers, info button) | n/a (received → sent → reviews → groups / friends → more, unchanged) | A blank friend / group name "—" was spoken "dash" → new `nameText` speaks "Unknown" / "未知" (`growth.unknownValue`) in the invite card, the row and the group header; the info (ⓘ) button glyph is now a 44 × 44 target. Checked: sent / review rows already stack at AX sizes, avatars hidden from VoiceOver, star has a label. Level B | Done |
| `pages/play/index` section C (城市定向 打卡 sheet, station header) | `NativeR2/CityOrientation/CityOrientationPunchSheet.swift` (`stationHeader`) | ✓ (mp-journey owns order: cover + 第 N 站 + done stamp → address → description → distance · hours → arrival → task, unchanged) | The done stamp on the cover was hidden from VoiceOver, so a finished station was never announced → spoken "Completed" / "已完成" (`playRoute.state.completed`); the 第 N 站 tag and the stamp are capped at `accessibility2` so at AX5 they stay small overlays instead of covering the cover art (the same facts are in the rows below at full size). Checked: distance / accuracy / lock rows are `LabeledContent` (stack at AX sizes), phase rows use system `ProgressView` / `Label`. Level A (map/game sheet, look unchanged) | Done |
| `subpackageRoam` roam-place-card (漫游 地点卡) | `NativeR2/MapHome/RoamMapHomePlaceCard.swift` (header facts row, team section) | ✓ (mp-roam owns order: title → 评分 · 类型 · 距离 → photo → 导航 / 详情 / 分享 → details, unchanged) | Facts row (rating · kind · distance) was a fixed `HStack` that broke mid-word at AX5 → `AnyLayout` stacks the facts one per line at accessibility sizes, dots dropped there; a failed rating "—" was spoken "Rating dash" → "Rating Unknown" / "评分 未知" (`ratingSpoken`); team members "3/5" was spoken "3 slash 5" → "3 of 5" (`a11y.value.ofTotal`), monospaced digits. Map panel files (`CYMapChrome`, `RoamBrowserView`) untouched per coordinator 02:05. Level A (map, look unchanged) | Done |
| `subpackageRoam` stamp camera + 投一张换一张 (印章拍摄 / 交换) | `NativeR2/FreeExplore/NativeStampCaptureView.swift` (`captionSection`, `exchangeSection`) | ✓ (mp-roam owns order: camera / denied → preview → caption + n/30 → 上传 → exchange slip 出发地 · 编号 · 留下的人 · 留下时间 → 给你的话, unchanged) | Caption counter "12/30" was spoken "12 slash 30" → "12 of 30" / "12，共 30" (`a11y.value.ofTotalText`); a missing 留下时间 "—" was spoken "dash" → "Unknown" / "未知" (`growth.unknownValue`). Checked: preview / stamp image and progress have labels, caption field grows 2–5 lines, slip rows are `LabeledContent`. Level A (celebration / stamp, look unchanged) | Done |
| `subpackageRoam/history` + `subpackageRoam/session` (漫游记录 / 本次漫游) | `RoamHistoryViews.swift` (total km, run card title row, session 本次路线 header) | ✓ (mp-roam owns order: total km → 次漫游 · 家店 · 用时 → tools → month heads → run cards; session: header → 本次路线 + date → stats → 解锁奖励 → 点亮地点 → 分享, unchanged) | No distance yet "— km" was spoken "dash km" → "Unknown km" / "未知 公里" (`growth.unknownValue`); at accessibility sizes the run-card date and the session date go under their title (`AnyLayout`) instead of squeezing the title to a few letters per line. Checked: run cards already have one combined VoiceOver label, medal rows are 44 pt, empty / loading / missing states use MP copy. Level B | Done |

| `subpackageMember/account/publish` story-cast sheet (角色编辑) | `MPGap/AccountPublish/ProjectEditCastMemberEditor.swift` (`colorSection`, `endingRow`) | ✓ (mp-publish owns order: avatar → name → voice / 录音 → 颜色 → 线索 → 结局, unchanged) | Six 44 pt colour swatches in a fixed `HStack` (6×44 + spacing) ran past the row on narrow phones → adaptive `LazyVGrid` that wraps; the three ending fields were read only by their placeholder → field labelled with its band (低 / 中 / 高), the visible band caption hidden from VoiceOver so it is not read twice. Checked: swatches keep label + selected trait, record row one button, clue error in `dangerText`. Level C | Done |
| `pages/club/topic` 导演台 (club topic director: 就绪 / 工具 / 复盘) | `ClubTopicDirectorMount.swift` (new `clubDirectorName`, readiness, team progress, leaderboards, recap stations) | ✓ (mp-club owns order: 就绪 stations → teams → blockers → tools → leaderboard → recap, unchanged) | Missing station / team / rank names and missing counts "—" were spoken "dash" → "Unknown" / "未知" (`growth.unknownValue`), rank prefix kept ("2. Unknown"); "3/5 站就绪" and "3/5 节点" spoken "3 of 5" / "3，共 5" (`a11y.value.ofTotal`), monospaced digits. Checked: rows are `LabeledContent` (stack at AX sizes), processing row has its words, recap station rows combined. Level C | Done |

### Run 60b (11-29, twin of run 60)
Merged `origin/ui/combined-r7`. Sweep d70797fe2 (01:51Z) contains run 58 (78a22918d): re-read `a11y-dt/en-a11y-badges-ax5.jpg` and `sheet-en.jpg`. The ring now sits above the summary and the counts stay trailing (runs 56 + 58 hold), but in English "Unlocked" still breaks mid-word ("Un- / locked"): the seal glyph and its gap take about a quarter of the row at AX5. Passport and Roam AX5 tiles: no regression. The club director duplicate of the parallel run 60 was dropped (theirs kept).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/badge-wall` (我的徽章, summary) | `DesignSystem/CYCityKit.swift` (`CYCollectedLockedSummary`, new `CYSummaryLabelStyle`) | ✓ (ring → 已收集 / 未解锁 → sections, unchanged) | At accessibility sizes the decorative seal / lock glyph drops (the word says it, the VoiceOver summary is unchanged), so "Unlocked" gets the width and no longer hyphenates; below AX sizes the glyph stays. Re-check on the next sweep's `a11y-badges-ax5`. Level B | Done |
| `publish/fabu/cast-sheet` 编辑角色 (cast member editor) | `MPGap/AccountPublish/ProjectEditCastMemberEditor.swift` (`recordRow`, `endingRow`) | ✓ (face → 名字* → 一句话身份 → 声音 → 颜色 → 你知道的 → 结局台词 → 删除角色, unchanged) | 用自己的声音录: the button label replaced the row, so VoiceOver never heard 已录好 / 上传中 → now its value; at accessibility sizes the status goes under the record label (`AnyLayout`) instead of squeezing it. (结局台词 / swatches: parallel run 60 row above.) Level C | Done |
| HTML games catalog + 我的提交 (no MP page; native external games) | `ExternalGameReviewScreens.swift` (`catalogRow`, `submissionRow`) | n/a (intro → kill-switch notice → catalog / error / empty → 我的提交; submissions: status → rows → 撤回 / 重新提交, unchanged) | Each game / submission name gets the header trait so the VoiceOver rotor jumps game to game (rows are `.contain` with 3–5 stops each). Checked: "—" meta / reject reason already spoken via `CurA11yDashText`, names wrap at AX sizes, actions are `CYPillButton` 44 pt, age-rating sheet has inline title + Cancel. Level C | Done |

### Run 61 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is build **d70797fe2** (01:51Z), which contains run 58 (78a22918d): `zh-Hans-a11y-badges-ax5.jpg` shows the ring above the summary and "已收集 3 / 未解锁 3" each on one row with the count trailing ✓ (coordinator 02:15 confirms); the en hyphenation of "Unlocked" is handled by run 60b above. Passport and roam AX5 shots: no regression. No `→ a11y-dt` rows in `k60-states-r3.md` and no `cursor-k60-a*` files yet.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/publish/components/d20-settings` (d20 与角色设定) | `MPGap/AccountPublish/ProjectEditD20Sheet.swift` (`attributeRow`) | ✓ (mp-publish owns order: 规则难度 → 规则 → 属性 → 更多规则, unchanged) | Attribute value "5 / 10" was spoken "5 slash 10" → "Starting value 5, maximum 10" / "开局值 5，最大值 10" (new key `mpPublish.d20.attr.valueSpoken`), monospaced digits. Checked: plain `Form` with `Stepper` / `LabeledContent` / `DisclosureGroup` (stack at AX sizes), segmented pickers use `cyAdaptiveSegmented`. Level C | Done |
| IM channel conversation (no MP page; native 频道消息) | `NativeChannelMessageConversationHost.swift` (`toolsMenu` 图片 submenu) | n/a (tool order unchanged) | An image with no sender and no time was listed as "—" (spoken "dash") → "Photo" / "图片" (`d7.channelChat.photo`). Checked: `+` menu label is 44 × 44 with an icon-only label that keeps its text for VoiceOver, mark-seen is a full-width button. Level B | Done |
| `pages/activity/pass*` bindings | `MPParityPassSession.swift` | n/a (bindings + order-detail host only) | No visible UI apart from the missing-order `CYEmptyState`; nothing to change. | Done (no change) |
| `pages/roam` city-board property sheet (地契 N08–N12) | `CityKit/CityPropertySheet.swift` (`CityFactTable`, `CityPropertySheet.body`, `actions`) | ✓ (mp-roam owns order: title → deed card → banner → fact table → issue → actions, unchanged) | Missing fact values ("—" for visits / challenge fee / distance) were spoken "dash" → "Unknown" / "未知" (`growth.unknownValue`); the deed card's expand spring now falls back to `CYMotion.reduced` under Reduce Motion (the drawer already did); "持有 3 / 5" caption `textTertiary` → `textSecondary` (4.5:1), monospaced, spoken "Holding 3 of 5" / "持有 3，共 5". Level A (map / game sheet, look unchanged) | Done |
| `pages/publishkit/components/topic-state-keys` (线索与物品 sheet) | `MPGap/AccountPublish/ProjectEditTopicKeysRow.swift` (`group` add row) | ✓ (mp-publish owns order: 线索 → 物品 → 标签, each rows → add; failed / read-only notes, unchanged) | Add row was a fixed `HStack` (name field + 添加) that squeezed the field to a few characters at AX5 → `AnyLayout` puts 添加 under the field at accessibility sizes. Checked: rows are `DisclosureGroup`s with system text, errors in `dangerText`, loading `ProgressView` with words. Level C | Done |
| club invitation feedback (合作邀约反馈, club owner) | `ClubInvitationFeedbackView.swift` | n/a (mp-club owns order) | Already speaks "—" partner / topic / status / amount as words, `LabeledContent` rows, `cyAdaptiveSegmented` direction picker. No change. Level C | Done (no change) |
| `pages/activity/baoming` 订单支付 section | `RegistrationPaySection.swift` (amount row, checking / paying rows) | ✓ (mp-activity owns order: 待支付金额 → Pay with → status → method rows / pay button, unchanged) | A missing amount ("—") was spoken as the value "dash" → "Unknown" / "未知" (`growth.unknownValue`); the checking-readiness and requesting-payment rows (spinner + words) are one VoiceOver element each, so the status is read in one stop. Checked: pay button `CYPillButton` 44 pt with label + hint, WeChat-not-ready reason is a footnote (P32), notices wrap. Level A (payment moment, look unchanged) | Done |
| `subpackageRoam` session record kv (总距离 / 时长 / 探店 / 到达 / 探索度) | `RoamExperienceComponents.swift` (`RoamRecordedStats`) | ✓ (MP kv order unchanged) | The four "—" fallbacks were spoken "dash" → "Unknown" / "未知"; at accessibility sizes each value goes under its label (`AnyLayout`) instead of squeezing label and value side by side. Level B | Done |
| home-return / city delta (no MP page) | `HomeReturnAndCityDeltaSectionView.swift` | n/a | Internal `*SectionView` showing proof / request ids (diagnostic surface, verbatim Chinese by design); out of the player scope, skipped. | Skipped (internal) |
| `subpackageA/pages/myproject` 我的模板 shelf | `TemplateAuthoringMineView.swift` | n/a (mp-publish owns order: read state → cards cover + N 次引用 → title → facts → actions → load more) | Checked: cover is one element ("N uses") or hidden with no count, title button keeps its text label, chevron decorative, load-more labelled, empty state `ContentUnavailableView`. No change. Level B | Done (no change) |
| QR scanner (扫码, no MP page; system scanner) | `NativeQRScanner.swift` | n/a | Checked: every state is `ContentUnavailableView` with `.borderedProminent` large actions, progress states have words, instructions on `.regularMaterial` inset at `.callout`. No change. Level C | Done (no change) |

### Run 62 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build **d70797fe2**, so the run 60b re-read waits. The twin run 61 pushed the same pay-amount and roam-stats fixes first; its version is kept (merge took theirs). No coordinator a11y-dt items open; no `→ a11y-dt` rows in `k60-states-r3.md`.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| (none, internal) | `UnifiedTicketExecutionMatrixSectionView.swift` | n/a | Not referenced by any view (internal 落地清单 matrix); not a player screen. | Skipped (no UI) |
| `pages/publishkit` story blocks (rich story forms) | `ProjectEditRichStoryForms.swift` (`ProjectEditRichBlockSummary`, `ProjectAlbumPhotoOrderButtons`) | ✓ (mp-publish owns order, unchanged) | Narrative "beat / field" caption was spoken "slash" (and showed a bare " / " when both were empty) → non-empty parts joined with " · "; album 上移 / 下移 buttons stack at accessibility sizes (`AnyLayout`). Level C | Done |
| `pages/club/governance` + `pages/club/roles` | `ClubOpsGovernanceSections.swift` (ban / member / case counts, member actions) | ✓ (mp-club owns order, unchanged) | Unknown counts "封禁 —" were spoken "dash" → "Unknown" / "未知" via `clubOpsGovSpokenCount` (`growth.unknownValue`, Text interpolation, no `String(localized:)`); 封禁 / 转让 buttons stack and use `.regular` control size at accessibility sizes so the member name is not squeezed and targets grow. Level C | Done |
| 创作者授权商店 (workshop commerce, no MP page; player creator, not merchant) | `WorkshopCommerceView.swift` (offer rows, reversal rows) | n/a (catalog → preview → order → license receipt, unchanged) | The previewed offer showed only a hidden checkmark → the row now carries the selected trait; reversal "kind / state" was spoken "slash" → " · ". Checked: rows wrap (`fixedSize` vertical), facts are label-over-value combined elements, notices have hidden decorative glyphs, confirmation dialog destructive role. Level C | Done |
| `pages/playkit/*` kit header (倒计时) | `PlayKitScreen.swift` (`header`) | ✓ (mp-journey owns order: eyebrow → title → lead / prompt / hint / sub → timer, unchanged) | The timer with no server clock had the accessibility value "—" (spoken "dash") → "Unknown" / "未知". Level A (play screen, look unchanged) | Done |
| `pages/roam` city territory command result (挑战结果) | `CityMonopolyTerritorySection.swift` (`resultCard`) | ✓ (mp-roam owns order: outcome banner → roll → fee split → reasons, unchanged) | Roll "12 + 3 = 15 / 14" and fee split "5 pts / 3 pts" were spoken with "slash" (and "dash" for a missing DC) → "d20 rolled 12, mods 3, total 15, DC 14" / "d20 掷出 12，修正 3，合计 15，难度 14" and "Fee split: defender 5 pts, burned 3 pts" / "费用去向：守方 …，销毁 …" (file's `copy` pattern). Level A | Done |

### Run 63 (11-29)
Merged `origin/ui/combined-r7` (180f01696, clean). Sweep index is build **8b103a0d8**, which does not contain run 60b, so the `a11y-badges-ax5` re-read waits (sheets read: badges / passport / roam AX5 unchanged, no regression). No coordinator a11y-dt items open; no `→ a11y-dt` rows in `k60-states-r3.md`.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| official published events (官方活动 publisher view) | `OfficialPrivateViews.swift` (`publishedEventRow`) | ✓ (title + status → city · category, unchanged) | Missing city "—" inside the concatenated source line was spoken "dash" → the line carries a spoken label "Unknown, category" / "未知, 分类" (`growth.unknownValue`). Level C | Done |
| `pages/roam` city acquisition title (地块认领) | `CityAcquisitionView.swift` (`titleContent`) | ✓ (mp-roam owns order, unchanged) | Debit / points-after / actions "—" `CYFactRow`s spoken "dash" → local `optionalFactRow` keeps the visible "—" and sets the value "Unknown" / "未知" (shared `CYFactRow` untouched). Level A | Done |
| play offline pack (离线包, no MP page) | `PlayRecoveryViews.swift` (`assetRow`) | n/a | Size + verified facts and the failed chip + Retry were fixed `HStack`s that squeezed at AX5 → `AnyLayout` stacks them at accessibility sizes; asset name `lineLimit(2)` → 6 at accessibility sizes. Level C | Done |
| `pages/club` managed projects (俱乐部项目) | `ClubManagedProjectsSection.swift` (`meta`) | ✓ (mp-club owns order: cover → name → time · N 人报名, unchanged) | A missing sign-up count "—" was spoken "dash" → spoken label "time, Unknown". Level B | Done |
| `pages/playkit` advanced authority strip | `PlayAdvancedView.swift` | ✓ (mp-journey owns order, unchanged) | Empty status and the server-less "Remaining —" spoken "Unknown" / "未知"; contract pin `test_wp11_session_location` updated (one-line reason) since the static "—" stays. Level A | Done |
| `subpackageMember` video bounty accruals (视频悬赏) | `VideoBountyView.swift` (`accruals`) | ✓ (mp-mine owns order, unchanged) | A missing payable amount "—" spoken "Unknown". Views "— / —" in `mp.vb.views` left (catalog string, i18n). Level C | Done |
| `pages/activity/detail` hero name | `E1ActivityDetailParts.swift` | ✓ (stats strip already spoke "Unknown" via `PageTemplateVoiceOver.spoken`) | Untitled activity "—" header spoken "Unknown". Level B | Done |
| `pages/club` check-in detail rows (签到明细) | `ClubCheckinRailView.swift` (`ClubCheckinDetailRows`) | ✓ (mp-club owns order, unchanged) | Display name and every missing row value "—" spoken "Unknown" via `PageTemplateVoiceOver.spoken`; row value formatting moved to a `shownValue` helper (type-simple). Level C | Done |
| map public layer story node (地图公开层 剧情点) | `MapPublicStoryNodeDetailView.swift` (`parentBlock`, `templateBlock`) | ✓ (mp-roam owns order: hero → source chip → parent theme → chapter → template, unchanged) | Missing theme / chapter / template titles "—" spoken "Unknown" via `PageTemplateVoiceOver.spoken`. Level B | Done |
| `pages/roam` city fairness (公平性) | `CityFairnessView.swift` (`ratioBlock`, `stamp`, `CityFairnessFactsBlock`) | ✓ (mp-roam owns order: ratio → stamp → missing → facts → read-only → members, unchanged) | Unknown ratio, metric version, fact revision and fact values "—" spoken "Unknown" (local `spokenFactRow` / `.accessibilityValue` on `CYFactRow`, shared row untouched). Member trailing t0 "—" (`CYListRow` trailing value) left. Level C | Done |
| `pages/activity/baoming` Alipay pay rows | `RegistrationAlipayPayRows.swift` | ✓ (mp-activity owns order, unchanged) | Checked: pay / again buttons `.borderedProminent` `.large` full width with the method in the label, progress rows are one element with words, warning glyph inside a `Label`. No change. Level A (payment moment) | Done (no change) |
| channel check-in (频道签到 + 排行) | `NativeChannelCheckinView.swift` (date rows, rank row) | ✓ (MP order unchanged) | Empty check-in / reminder dates "—" spoken "Unknown" (new `dateRow` helper keeps the long body cheap to type-check); a missing rank number and a blank nickname "—" spoken "Unknown". Level B | Done |
| `pages/roam` city board ledger totals (地租账本) | `CityKit/CityBoardScreens.swift` (`total`) | ✓ (mp-roam owns order, unchanged) | Missing totals "—" spoken "Unknown". The board stat strip ("Holding 3 / 5", "—" points / season) uses the shared `CYPlainStat`, which has no spoken-value field → left for ds-consistency (see For other lanes). Level A | Done (strip: other lane) |
| run 64 (twin of 63c, merged onto it) — city rent ledger layout + check-in history | `CityKit/CityBoardScreens.swift` (`CityRentLedgerView`), `NativeChannelCheckinView.swift` (`historyRow`) | ✓ (order unchanged) | Three equal-width `dataXL` totals squeezed side by side at AX5 → stack leading at accessibility sizes, labels wrap. Event rows (photo · place · visitor/time · +granted · state) were a fixed `HStack` + `Spacer` → stack at accessibility sizes, meta line wraps. History rows' empty date "—" spoken "Unknown". 63c's spoken labels kept. Level C | Done |

### Run 65 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build **8b103a0d8**, so the `a11y-badges-ax5` re-read waits.
Not done item: fresh scripted scan of player views for `Text(verbatim: x ?? "—")` with no accessibility label (26 files, Merchant / Fixture /
Diagnostics / SectionView skipped). New helper `PageTemplateVoiceOver.spoken(optional:)` (nil or "—" → "Unknown" / "未知" via `curA11y.unknown`,
else the value) so each call site stays one expression; visible text unchanged, MP order unchanged.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/activity/baoming` group tier / coupons (WP07) | `WP07CommerceViews.swift` (tier, total, coupon name) | ✓ (mp-activity owns order) | Missing values spoken "Unknown" instead of "dash". Level A (payment) | Done |
| channel appeal detail (频道申诉) | `NativeChannelAppealEntry.swift` (event time, fact rows) | ✓ | Same | Done |
| bundle detail / order summary / launch (套票) | `BundleDetailView.swift`, `BundleOrderSummarySheet.swift`, `FreeExploreBundleLaunchView.swift`, `NativeR2/FreeExplore/NativeFreeExploreBundleDetailView.swift` | ✓ (mp-activity owns order) | Merchant name, price, item name, registration no., store name: missing → "Unknown". Level A (price) | Done |
| `subpackageRoam` live session medals + finish report | `RoamLiveSessionView.swift` (journey / shop medals), `RoamFinishReportView.swift` (footprints value, stat cells) | ✓ (mp-roam owns order) | Missing medal / stat values spoken "Unknown"; footprints card value (children ignored) now "Unknown" instead of "dash". Level B | Done |
| `pages/roam` map place card rating | `NativeR2/MapHome/RoamMapHomePlaceCard.swift` | ✓ | Failed rating "—" spoken "Unknown". (Panel files `CYMapChrome` / `RoamBrowserView` not touched.) Level B | Done |
| `pages/publish` modes (place / facts) | `PublishingModesViews.swift` | ✓ (mp-publish owns order) | Reverted: the file is sha-pinned by `test_activity_publishing_wizard` (prefix / quick slices); unconfirmed place and fact rows still read "dash" → mp-publish (For other lanes). | Not done (other lane) |
| wallet balance hero | `WalletCommerceViews.swift` | ✓ (mp-mine owns order) | Missing balance spoken "Unknown". Level A | Done |
| friends metadata / channel invite / delivery log | `NativeFriendMetadataView.swift`, `NativeFriendChannelInviteEntry.swift`, `NativeNotificationDeliveryLogView.swift` | ✓ | Group name, position, space name, event name: missing → "Unknown". Level C | Done |
| creator center income / metrics | `CreatorContentViews.swift` | ✓ | Missing income amount and metric counts spoken "Unknown". Level C | Done |
| cooperation / club topic / governance headers | `CooperationContextualViews.swift`, `ClubTopicDetailRows.swift`, `ClubGovernanceViews.swift` | ✓ (mp-club owns order) | Missing value lines and topic names spoken "Unknown". Level C | Done |
| `pages/activity/detail` category | `ActivityDetailView.swift` | ✓ | Missing category spoken "Unknown". Level B | Done |
| growth leaderboard podium (成长榜 前三) | `GrowthLeaderboardView.swift` (`column` value → `podiumSpokenValue`) | ✓ (order unchanged) | Combined value read "dash，dash points" for a nameless entry; now the visible fallback name ("Explorer"), "Unknown" for a missing score, and a plain ", " instead of the Chinese comma in English. Level B | Done |
| skipped in this scan | `CityGamePanel.swift` (already `CYFractionSpeech`), `BundleExitSwapView.swift` (name + date concatenation), `CityMonopolyTerritorySection.swift`, `DesignSystem/*` (K26) | — | Left; exit-swap goes to Not done | Not done |

### Run 66 (11-29)
Merged `origin/ui/combined-r7`. Sweep index unchanged, so the `a11y-badges-ax5` re-read still waits.
Not done item: `BundleExitSwapView` target label, then `?? "—"` values passed through local helpers.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/free-explore` swap targets | `BundleExitSwapView.swift` (target button) | ✓ (order unchanged) | Merchant name · valid-until line built once; a missing name is spoken "Unknown" instead of "dash" (`spoken(_:locale:)`). Level B | Done |
| roam passport history (足迹护照 统计 / 记录) | `RoamPassportHistoryView.swift` (`metric`, record distance) | ✓ (mp-roam owns order) | Missing trip distance / days / shops spoken "Unknown". Level C | Done |
| playkit walk (步数) stat tiles | `PlayKitDecisionProgressViews.swift` (`walkTile`) | ✓ (mp-journey owns order) | Missing goal / CO2 tile value spoken "Unknown". Level C | Done |
| club roster card (报名名单 / 成员) count | `ClubKit/ClubRosterCardKit.swift` (`spokenCount(locale:)`) | ✓ (mp-club owns order) | Card value read "5 slash 50" / "dash slash 50"; now "5 of 50" (`a11y.value.ofTotal`), an unknown side "Unknown". Visible "5 / 50" unchanged. Level B | Done |
| roam time capsule (时光胶囊) list + opened card | `RoamPassportPrivateToolsViews.swift` (`RoamCapsuleContent.spokenDate`) | ✓ (mp-roam owns order) | Written-on / unlocks-on / open-ready / opened-meta lines read "dash" for a missing date; now "Unknown" / "未知" in the same catalog sentence. Level C | Done |
| skipped | `MemberAreaPopupSurfaces` swap confirm message (formatted catalog string with "—") | — | Need a spoken form in the catalog string or helper; next run | Not done |

### Run 67 (11-29)
Merged `origin/ui/combined-r7` (already up to date). Sweep index still build 8b103a0d8, so the `a11y-badges-ax5` re-read still waits. No `→ a11y-dt` rows in `k60-states-r3.md`.
Not done items: run 66 leftovers (swap-confirm message, `NearbyTeamMapViews` fallbacks).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember/free-explore` swap confirm (改选商家) + every member confirm sheet | `MemberAreaPopupSurfaces.swift` (`MemberConfirmSheet` message) | ✓ (title → message → consequences → confirm / cancel, unchanged) | A message carrying "—" (swap target with no merchant name: "Switch to —.") was read "dash"; the message now speaks through `PageTemplateVoiceOver.spoken(_:locale:)` ("Unknown" / "未知"); visible text unchanged. Level C | Done |
| `pages/team` nearby teams (附近队伍 map + list) | `NearbyTeamMapViews.swift` (list header, range chip, sub-line distance) | ✓ (mp-roam owns order) | Radius fallback "—" (read "dash") → the Chinese-style range text the CN UI already shows; an invalid distance is dropped from the sub-line instead of reading "dash"; valid values unchanged (`LocaleDisplay.distanceArgument`). Level B | Done |
| `pages/index/index` rails (编辑精选 / 附近活动 / 即将上线 shelf cards) | `HomeFeedView.swift` (`HomeFeedShelfLockup` meta line) | ✓ (mp-home owns order) | The combined card read "… · dash" when the price (or time) is unknown; the meta line now speaks through `PageTemplateVoiceOver.spoken(_:locale:)` ("Unknown"); visible "—" unchanged. Checked: `CityDeedCard` speaks its own summary (children ignored), so its visible "—" values need no label. Level B | Done |

## Run 68 (2026-11-29, half-hourly)

Merged `origin/ui/combined-r7` (up to date). Sweep index is still build **8b103a0d8** (02:51Z), older than run 60b, so the `a11y-badges-ax5` re-read waits (en shot still shows "Un-/locked", expected for that build). No open coordinator a11y-dt items; no `→ a11y-dt` rows in `k60-states-r3.md`. Run 67 next step: `LabeledContent` callers passing "—" with no spoken value (player files; `CYFactRow` callers need a spoken-value field in `App/DesignSystem`, K26, so they stay noted).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/playkit` timed challenge (stopwatch / type-in) | `PlayKitTimedChallengeView.swift` (target, tolerance, attempts, attempt limit) | ✓ (mp-journey owns order) | Unknown values shown as "—" were read "dash"; they now speak "Unknown" / "未知" (`PageTemplateVoiceOver.spoken(optional:)`); visible text unchanged. Level C | Done |
| `pages/play` leaderboard (我的排名) | `PlayExperienceView.swift` (`playx.leaderboard.me`) | ✓ | An unranked player heard "dash · 120"; now "Unknown · 120". Level C | Done |
| `subpackageMember` profile edit (路线偏好 count) | `ProfileEditView.swift` (`context.preferences.selected`) | ✓ (mp-mine owns order) | `LabeledContent(value: "—")` → content closure with a spoken Unknown; known counts unchanged. Level C | Done |
| `pages/club` ops review (member role) | `ClubOperationsReviewView.swift` (`club.ops.member`) | ✓ (mp-club owns order) | A member without a nickname is spoken "Unknown" instead of "dash". Level C | Done |

Gesture scan (player files): `onLongPressGesture` — only `CityHoldButton` (has an accessibility action). `DragGesture` — 16 files; all have a button / adjustable / custom-action alternative except `ObjectCardPileView` (host swaps to the grid under VoiceOver and Reduce Motion, verified) and `ConfigR4Kit.EditorDragReorderStack` (no callers, unreachable; if a lane mounts it, it needs `accessibilityAction(named: "Move up/down")` per row). No change.

## Run 69 (2026-11-29, hourly)

Merged `origin/ui/combined-r7` (up to date). Sweep index still build **8b103a0d8**, so the `a11y-badges-ax5` re-read waits. No open coordinator a11y-dt items; no `→ a11y-dt` rows in `k60-states-r3.md`. New scan: **buttons nested inside `.accessibilityElement(children: .combine)`** (player files; 33 hits read). 27 are fine: the combine sits on the Button / NavigationLink itself, so there's one control. In 5, a second control sits inside a combined row, so VoiceOver merged its label into the row text and the action was unreliable. Those 5 now hide the inner control and expose it as a named rotor action:

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/publish` editor kit (toast with 撤销) | `EditorKitFeedback.swift` (`EditorToast`) | ✓ (mp-publish owns order) | The combined, static-text HUD swallowed Undo; Undo is now an `accessibilityActions` button (same title); visible button unchanged. Level C | Done |
| `pages/club` post reference picker (已选记录 chip ✕) | `MPGap/Club/ClubGapRemainingViews.swift` | ✓ (mp-club owns order) | The clear ✕ was merged into the chip text; now hidden and offered as the named action "club.postRef.clear". Level C | Done |
| `pages/club` topic detail (报名参与者 row, call) | `ClubTopicDetailRows.swift` | ✓ (mp-club owns order) | The row read "name, time, phone, Call name, status"; now "name, time, phone, status" with a named Call action. Level C | Done |
| `pages/play` story chapter line (speaker margin name) | `CastViews.swift` (`ChapterStoryLineView`) | ✓ (mp-journey owns order) | The line read "Open X's card, text"; now "X, text" with a named "open card" action. Level C | Done |
| `pages/play` NR2 reader role line (avatar → cast card) | `NativeR2/Story/NR2StoryReaderParts.swift` (`NR2RoleLineRow`) | ✓ (mp-journey owns order) | The speaker name was spoken twice (avatar label + name text) and the card was only reachable through the context menu; the avatar is hidden when the name is shown, and "View role" is a named action. Level C | Done |
| checked, no change | `CooperationInviteDetailView` (combine is on the parties row only), `TopicXcxSections` lineup (link is the only control), `ClubPayoutReceiverView` (combine inside the link), `ActiveSessionMiniBar`, `IMDriftEntries`, `PassportView`, `MemberHomeHeader`, `MemberRecordsSection`, `RoamHomeTabsView`, `TopicTeamsCard`, `PlayRouteMapView`, `JourneyReportViews` and 15 more (combine on the single control) | — | — | Done |

Follow-up scan, same run: `.accessibilityElement(children: .ignore)` on controls (13 hits read; 10 already add `.isButton` / an action / an adjustable action).

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/coop` invite detail (评分 stars) | `CooperationInviteActionSections.swift` | ✓ (mp-activity owns order) | The adjustable rating read "dash" when unrated and "3 slash 5" otherwise; now "Unknown" / "3 of 5" (`a11y.value.ofTotal`). Visible text unchanged. Level C | Done |
| `pages/publish` chapter atmosphere (氛围色 presets) | `ProjectChapterAtmosphereFields.swift` | ✓ (mp-publish owns order) | The ignored-children preset buttons had no button trait; now `.isButton` (+ `.isSelected`). Level C | Done |
| `pages/topic` theme badge (主题徽章) | `TopicXcxThemeBadge.swift` | ✓ (mp-publish owns order) | The badge opens its detail sheet but wasn't announced as a button; it now adds `.isButton`. Level C | Done |

## Run 70 (2026-11-29, half-hourly)

Rebased on `origin/design/r3-a11y` (branch already contains `ui/combined-r7`). Brief: no new coordinator finding for this lane since 23:40 (closed). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. Next pages without a row: scan of every player `Slider` (14 hits) for a missing label or a percentage value where a time should be spoken.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `subpackageMember` own media audio preview | `OwnMediaAudioPreviewView.swift` | ✓ (mp-mine owns order) | The position slider was read as a percentage ("40%"); it now speaks the time ("12 seconds"). The "12 / 30 s" readout read "12 slash 30 s"; it now says "12 of 30". Visible text unchanged. Level C | Done |
| `pages/template` creator hidden-object x / y | `TemplateCreatorConfigurationView.swift` | ✓ (mp-publish owns order) | The x / y position slider had no label (VoiceOver said only "50%"); it is now named after its field. Level C | Done |
| checked, no change (follow-up scan) | All 31 player `DatePicker`s have a title or label closure (the one `.labelsHidden()` graphical picker sits under its own label). Every icon-only `Menu` / `Button` label (`} label: { Image(systemName:`) has an `accessibilityLabel` or a `pageTemplateControl` label. | — | — | — |
| checked, no change | `TemplateImageCropView`, `ProjectNodeImageCrop`, `ProjectTopicMediaHost` crop sliders (labelled; a percentage fits), `TemplatePhotoFrameEditor` opacity, `TemplateScanResponseEditor` scale, `PublisherLifecycleViews` price (label + ¥ value), `NR2StoryAudioTransport` scrubber (label + spoken time), `TemplateSensorRehearsalView` bearing (label closure) | — | — | — |

## Run 71 (2026-11-29, hourly)

Merged `origin/ui/combined-r7` (up to date). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding; no `→ a11y-dt` rows in `k60-states-r3.md`. Not done item `BundleExitSwapView.swift:94` is already fine: `PageTemplateVoiceOver.spoken(_:locale:)` replaces an embedded "—" with "Unknown", so the target label no longer reads "dash" (closed). New scan: every player `ProgressView(value:)` / `Gauge` (52 hits read) for a bar with no label (VoiceOver said only "50 percent") or a bar that repeats the count read by the row next to it.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/play` prefab story walk scene | `PlayPrefabRuntimeView.swift` (`.walk`) | ✓ (mp-journey owns order) | The walk bar had no label; it is now "Walking animation progress" / "步行动画进度" (new key `playx.prefab.walk.progress`). Level C | Done |
| `pages/topic` route progress (路线进度) | `MPGap/PlayerContent/TopicRouteMapAndTeamsSection.swift` | ✓ (mp-publish owns order) | The bar repeated "3 of 6" from the row above as an unlabeled percentage; it is hidden from VoiceOver. Level C | Done |
| `pages/play` session status (进度) | `PlaySessionView.swift` | ✓ (mp-journey owns order) | Same duplicate: the bar is hidden; the `LabeledContent` still speaks "Progress, 3 of 6". Level C | Done |
| `pages/template` timer rehearsal (countdown) | `TemplateTimerRehearsalView.swift` | ✓ (mp-publish owns order) | The unlabeled countdown bar is hidden; the reading above it already speaks the remaining time. Level C | Done |
| `pages/template` sensor rehearsal (已保持) | `TemplateSensorRehearsalView.swift` | ✓ (mp-publish owns order) | The bar is hidden (duplicate of the held row) and the "1.5 / 3.0" value now speaks "1.5 of 3.0" (`a11y.value.ofTotalText`) instead of "slash". Visible text unchanged. Level C | Done |
| checked, no change | 47 other hits carry a label, a label closure, a `currentValueLabel`, or sit inside a combined / ignored element with its own label (`PassMembershipViews`, `NativeMotionReminderViews`, `CityOrientationNavComponents`, `GroupPollViews`, `ChallengePOIView`, `PlayKitSensorChallengeView`, `RoamExperienceComponents` and others) | — | — | — |

## Run 72 (2026-11-29, half-hourly)

Branch up to date with `origin/design/r3-a11y` (run 71) and `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding; no `→ a11y-dt` rows in `k60-states-r3.md`. Not done idea from run 71: form controls whose label is empty. `.labelsHidden()` keeps the label for VoiceOver, so the 35 `.labelsHidden()` hits are fine; the risk is `Picker("")` / `TextField("")` with no `accessibilityLabel`. This matters at AX sizes: `cyAdaptiveSegmented` turns every segmented picker into a menu picker, which VoiceOver then reads as just the value ("Match all, pop up button"), with no field name.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/publish` story rule editor (触发条件 / 产生效果) | `StoryRuleEditorView.swift` | ✓ (mp-publish owns order) | 7 unnamed pickers get names: Match mode / 满足方式 (top + group), Is or is not / 是否满足, Target / 目标, Comparison / 比较方式, Check result / 检定结果, Change / 变化方式 (new `storyRule.a11y.*` keys). `.labelsHidden()` keeps the look unchanged. Level C | Done |
| `pages/search2` / `pages/searchmap` mode bar | `HomeSearchTabParityViews.swift` (`UnifiedSearchModeBar`) | ✓ (mp-home owns order) | List/Map picker is named View / 显示方式 and the map scope picker Map range / 地图范围 (`unifiedSearch.a11y.*`); both were already `.labelsHidden()`. Level C | Done |
| `pages/publishkit` gameplay preset free-text field | `GameplayPresetSection.swift` | ✓ | `TextField("")` had no label; it now speaks the field's own label. Level C | Done |
| channel message recall reason | `NativeChannelMessageActionSheet.swift` | ✓ | The reason field only had a placeholder, so once text was typed VoiceOver lost the name; it gets `accessibilityLabel("message.reason")`, the same pattern as the message search fields. Level C | Done |
| checked, no change | `NativeChannelMessageSearchView` (3 fields already labelled), `CurA11yField` (labelled), the `Toggle(isOn:) { label }` hits (all carry a label view) | — | — | — |

## Run 73 (2026-11-29, hourly)

Merged `origin/ui/combined-r7` (up to date). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding; no `→ a11y-dt` rows in `k60-states-r3.md`. Not done idea from run 72: icon-only `Menu` / `ShareLink` / `Link` labels. All 9 player hits already carry an accessibility label (ExternalGameImport, TopicXcx share, SquareXcx share, ProfileFavoriteRemoval, EditorKitCards, MyProjectTab, AccountCollectionFavorites, ClubOpsEventInlineRoster). A follow-up scan of icon-only `Button` / `ShareLink` labels with no frame or hit wrapper found 9 more. Toolbar and `Menu` labels (ModCreatorIncome refresh, Welcome more, TicketPass overflow) get system sizing, so they were left alone. The 4 below were too small to tap reliably.

| MP page | Native file | MP sections | Optimization | Status |
|---|---|---|---|---|
| `pages/square` feed card counters | `SquareXcxPostCard.swift` (`counters`) | ✓ (mp-activity owns order) | The share icon was caption-size (~12 pt target), so it now gets a 44 pt frame and content shape. An unknown like or comment count read "dash"; it now reads "Likes unknown" / "点赞数未知" and "Comments unknown" / "评论数未知" (new `square.xcx.*UnknownA11y` keys). The spoken count now goes through `SquareCountDisplay.known`, so a negative sentinel no longer reads "-1 likes" while the screen shows "—". Level C | Done |
| review composer photo strip | `ContextualReviewComposer.swift` | ✓ | The remove-photo ✕ on each thumbnail was body-size; it now gets a 44 pt frame and content shape. The label is unchanged ("Remove photo N"). Level C | Done |
| node list favourite star | `PlayerGapViews.swift` | ✓ | The star had no frame (~17 pt); it now gets a 44 pt frame. `.borderless` makes a tap on the node name stop toggling the favourite. Level C | Done |
| story audio player transport | `NativeR2/Story/NR2StoryAudioTransport.swift` | ✓ | The −15 s, +15 s and next-clip buttons (`.title` / `.title2` glyphs, 22–28 pt) now get a 44 pt minimum frame. The play/pause button (`.largeTitle`, large scale) was already big enough. Level C | Done |

### Run 74 (11-29)

Branch up to date with `origin/design/r3-a11y` (run 73) and `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Run 73 idea scanned: every player `onLongPressGesture` / `LongPressGesture` (5 hits) already has a VoiceOver action or is decorative (ticket tilt), and `EditorDragReorderStack` has no caller. `.swipeActions` / `.contextMenu` are exposed by iOS as VoiceOver actions, so they need nothing. Repeating symbol effects (`.pulse`, `.variableColor`) on 3 files without a Reduce Motion check are opacity-only, which the system keeps under Reduce Motion (left alone). Then a `minimumScaleFactor` scan (31 hits): numbers in rings or stat tiles shrink on purpose. Two places shrank or clipped text at accessibility sizes, and those now stack instead:

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/search2` 类别 capsules | `GlobalSearchView.swift` (category capsule label) | ✓ (mp-home owns order) | At accessibility sizes the capsules already sit in a column, but `.fixedSize()` + one line let a long category name run past the screen edge. At AX sizes the name now wraps inside its capsule; normal sizes keep one line at natural width (16:37 sweep fix kept). Digest re-pinned in `test_global_search_category_recovery` with the reason. Level B | Done |
| `pages/play` journey record progress (发现进度) | `JourneyNarrativeView.swift` (`progress(found:total:)`) | ✓ (mp-journey owns order) | Ring and "12 / 20" sat side by side, and the count shrank to 60% at AX sizes. At AX sizes the count now goes under the ring at full size (`AnyLayout`, same order, the VoiceOver "12 of 20" stays). Level B | Done |

### Run 75 (11-29)

Branch up to date with `origin/design/r3-a11y` (run 74) and `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8 (02:51Z), so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding; no `→ a11y-dt` rows in `k60-states-r3.md`. Worked the run 74 "pages without a row" list.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageB/pages/im/list` 收件箱 | `MessagingHomeView.swift`, `IMInboxViews.swift` (`IMInboxRow`) | ✓ (mp-activity / mp-nav own order) | Checked: row combined into one element, avatar hidden, mute glyph labelled, name/preview wrap at xxLarge+, swipe actions mirrored in the context menu (VoiceOver actions), section headers carry the header trait, toolbar Read all has a title. Clean, no edit. | Done |
| `pages/club/detail` 活动日历 (P045) | `ClubEventCalendarView.swift` | ✓ (mp-club owns order) | VoiceOver read the MP month "2026-11" and day "2026-11-29" as numbers with dashes, and the day cell said "1 activities". Month header, AX-size day headers and the selected-day header now speak the written date ("November 2026" / "2026年11月"), day cells speak "November 29, 2026, 1 activity" with a new plural key `club.calendar.dayCount %lld` (en one/other, zh-Hans); AX-size day headers get the header trait. Visible MP text unchanged. | Done |
| member 好友 list + detail | `NativeFriendDirectoryView.swift` | ✓ (mp-mine owns order) | Section header "Friends · —" (count unknown), a nameless row and the nameless detail title read "dash"; now spoken "Unknown" via `PageTemplateVoiceOver.spoken`. Rows already combine name + remark + starred glyph label. | Done |
| `subpackageP3/pages/stamp-camera/index` | `RoamStampCameraView.swift` (caption counter) | ✓ (mp-roam owns order) | Caption counter "12/30" read "12 slash 30"; now "12 of 30" (`a11y.value.ofTotalText`). Capture button, denied/issue states and the created seal were already labelled with 44 pt targets. | Done |

### Run 76 (11-29)

Branch up to date with `origin/design/r3-a11y` (run 75) and `origin/ui/combined-r7`. No new coordinator a11y-dt finding. Worked the run 75 "pages without a row" list.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageB/pages/im/chat` 聊天 | `MessagingHistoryView.swift` | ✓ (mp-activity owns order) | Earlier-failure value and the per-message timestamp show "—" when unknown and VoiceOver read "dash"; both now speak "Unknown" (`PageTemplateVoiceOver.spoken(optional:)`). Visible text unchanged. | Done |
| message detail | `MessagingMessageDetailView.swift` | ✓ (mp-activity owns order) | Created-at and fact rows (`playerFactOrDash`) read "dash" when blank; now "Unknown". Card icon tile already hidden, drops at AX sizes. | Done |
| member score appeal detail | `MemberScoreAppealDetailView.swift` | ✓ (mp-mine owns order) | Blank title read "dash"; now "Unknown". | Done |

### Run 77 (11-29)

Branch up to date with `origin/design/r3-a11y` (run 76) and `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 76 Not done list.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageB/pages/im/chat` 聊天 title | `MessagingHistoryView.swift` (`.principal`) | ✓ (mp-activity owns order) | At AX sizes the conversation name was removed, so the combined title element spoke only the avatar. The name now stays (two lines, one at AX sizes), capped at xxxLarge like the system inline title, with the Large Content Viewer and the header trait. | Done |
| club channel chat (P04x 频道) | `ClubChannelMessagingView.swift` (`channelTopBar` principal, burst date divider) | ✓ (mp-club owns order) | Principal title used `cyWrapText` (unlimited lines, vertical fixedSize) inside the fixed-height nav bar, so an AX5 channel name spilled over the transcript. Now two lines (one at AX sizes), capped at xxxLarge, with the Large Content Viewer. The date divider ("Today" / date) is now one header element, so the VoiceOver headings rotor jumps by day. The pin in `test_accessibility_hardening_wave` was updated with the reason. Icon buttons were checked: list, ···, cancel reply and send are all labelled at 44 pt. | Done |
| member 好友 filter menu | `NativeFriendDirectoryView.swift` | ✓ (mp-mine owns order) | The active filter showed only as the icon fill. The menu now carries the accessibility value "Filter on" / "已筛选" (new key `friendDirectory.filterOn`, en + zh-Hans). | Done |

## Run 78 (2026-11-29)
Merged `origin/ui/combined-r7` (2 commits, clean). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 77 Not done item: `Text` inside fixed-height / fixed-size containers. All 50 player `.frame(height: N)` hits read: covers, maps, charts, skeleton bars and spacers, no text clipped. Fixed `width × height` tiles holding text: 2 hits.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| play kit 猜词 (hangman) letter tiles | `PlayKitQuestoViews.swift` (`cell`) | ✓ (mp-journey owns order) | The `.title` letter sat in a fixed 34 × 44 tile (a word must stay on one line), so from xxLarge up it truncated to "…". The letter now stops growing at Large, and the tile shows the letter in the Large Content Viewer; VoiceOver still reads "letter N, X". | Done |
| play 角色 cast avatars (chapter line, cast rail, 28-56 pt) | `CastViews.swift` (`CastAvatar`) | ✓ (mp-journey owns order) | The `.title3` initial in a fixed circle was cut by the circle clip from xxLarge up (28 pt line avatar worst). The initial now stops at Large; the avatar stays decorative (hidden), the name beside it speaks. Other initial avatars checked: `ProfileParticipantsView`, Questo suspect / confirm and city orientation team faces already use `@ScaledMetric` or drop at AX sizes. | Done |
| club calendar month grid | `ClubComponents.swift` (`E3MonthGrid`) | — | Already capped at xxxLarge; only used by a design fixture, so the " •" event marker in its label was left. | Checked |

## Run 79 (2026-11-29)
Branch up to date with `origin/design/r3-a11y` (run 78) and `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 78 Not done item: play-kit tiles with fixed sizes at AX sizes, and initial avatars.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| play kit 宾果 (bingo board, kit view) | `PlayKitDecisionProgressViews.swift` (`bingoBoard`), `PlayKitScreen.swift` (`dynamicTypeSize`) | ✓ (mp-journey owns order; 3×3 board, banner, count, footnote, lines, full reward kept) | At AX sizes the three ~110 pt columns broke `.cardTitle` cell titles letter by letter. The board is one column at accessibility sizes; cell numbers keep the board order and VoiceOver still reads "filled / empty". | Done |
| play kit 宾果 (native r2 game) | `NativeR2/Games/NativeGameSortKits.swift` (`nativeBingo` grid) | ✓ | Same 3-column grid with `.lineLimit(3)` titles and `.lineLimit(2)` "how" text, cut to "…" at AX sizes. One column at accessibility sizes. | Done |
| play kit 掷骰 / 抛硬币 / 宝藏卡 | `PlayKitDecisionProgressViews.swift` | ✓ | Die faces (72 pt), coin and card glyphs are fixed images (hidden or labelled by value); dice total and sum line are text styles that wrap. No change. | Checked |
| play kit 问答 / 估价 / 隐藏物 | `PlayKitQuestionForms.swift` | ✓ | Estimate wheel height is `@ScaledMetric`; picture options wrap to 2 lines with `fixedSize`; tries-left dots are one element "n of N". No change. | Checked |
| initial avatars without `@ScaledMetric` | `GrowthCenterView` (`GrowthBadgeMomentRow`), `ClubChannelMessagingView` system sender, `MemberRound4Views` shelf cover | ✓ | Badge tile is `minWidth/minHeight` 40 (grows, hidden); channel system initial is capped at 48 with `minimumScaleFactor`; shelf placeholder is a 120 pt cover. No change. | Checked |

## Run 80 (2026-11-29)
Branch up to date with `origin/design/r3-a11y` (run 79); merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 79 Not done item: multi-column `LazyVGrid` with `.flexible()` columns and text cells at AX sizes (26 player files read; grids already adapting: TopicXcx, RoamFinishReport, CYRecordStatGrid, CityOrientationFinishSummary, FreeExploration, ClubStats, ObjectBadge, RoamStamp, both bingo boards).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| play kit 问答 picture options (`playkit-qa` PICK with images) | `NativeR2/Games/NativeGameAnswerKits.swift` (`nativeQA`, `nativePictureOption`) | ✓ (mp-journey owns order) | In the two ~150 pt columns at AX sizes, the "A option" label was cut to 2 lines ("…"). The grid is one column at accessibility sizes and the label wraps fully; VoiceOver still reads "picture option A, description". | Done |
| play kit 估价对对碰 (`playkit-pricepair` posters) | same file (`nativePricePair`) | ✓ (picture, judged mark, name, revealed note kept) | `.headline` names and the judged-mark capsule over the picture broke word by word in two columns at AX sizes. One column at accessibility sizes. | Done |
| 物品卡 card pile (`OCARDS-2`) | `MPGap/PlayRoam/PlayRoamRound4Views.swift` (`ObjectCardPileView`) | ✓ | The pile puts each card in a fixed 96 × 120 frame, which clips the title at AX sizes. At accessibility sizes it uses the grid fallback (already used for Reduce Motion / VoiceOver), with 2 columns instead of 3. Same cards, same order. | Done |
| 发布 › 宾果 editor (`mpPublish.bingo`, 3×3 cells) | `MPGap/AccountPublish/ProjectEditBingoPage.swift` | ✓ (mp-publish owns order; display order kept) | Cell label + condition text in three ~100 pt columns broke letter by letter at AX sizes. One column at accessibility sizes; cells keep the display order and the "cell N" label. | Done |
| jigsaw grids, NPC look picker, blind-taste cups | `PlayKitNewGameForms`, `NativeGameKitsC`, `ProjectEditFlowParity`, `NativeGameKitsB` | ✓ | Puzzle grids must keep rows × cols (only a "#n" caption); look picker is 64 pt images (adaptive); cups are short ids (adaptive). No change. `BadgeWallTwoColumnGridView` has no caller. | Checked |
| 漫游 › 附近跑者 runner detail (`ROAM-r11-4`) | `MPGap/PlayRoam/RoamRunnerDetailView.swift` | ✓ (mp-roam owns order) | 领地 / 店铺 / 步行 `.numericTitle` stats shared one row, so the walking time broke mid-word at AX sizes. At accessibility sizes they stack (`AnyLayout` VStack); same cells, same order, each still one VoiceOver element. | Done |
| 漫游 Home › 漫游护照 strip (`pages/roam/index` wxml passport) | `RoamHomeTabsView.swift` (`RoamHomePassportView`) | ✓ (trips · shops · days · km kept) | Four `.sectionTitle` cells in one row (about 80 pt each at AX5). They stack at accessibility sizes. | Done |
| 漫游 live topic sheet stats | `RoamLiveTopicSheet.swift` | ✓ | Sessions / walk / distance (distance + walk text joined) broke word by word in three cells. They stack at accessibility sizes. | Done |
| 广场 Strava-style activity card | `SquareCloudFeedViews.swift` (`SquareCloudStravaBlock`) | ✓ (mp-activity owns order) | Distance / nodes / duration in three cells. They stack at accessibility sizes. | Done |
| 漫游历史 run card | `RoamSubpageParityViews.swift` (`RoamRunCardParityMeta`) | ✓ | km / shops / duration in three cells. They stack at accessibility sizes (the card is one combined VoiceOver element, unchanged). | Done |

## Run 81 (2026-11-29)
Branch up to date with `origin/design/r3-a11y` (run 80); merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 80 Not done item: equal-width `HStack` rows built from `metric` / `tile` / `pill` / `cell` helpers (21 files without an AX switch read), then a scripted scan of `HStack`s with 2+ `maxWidth: .infinity` text cells and no `ViewThatFits` / AX switch (5 hits).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| city game 城市大富翁 panel (actions · holdings · points) | `CityGamePanel.swift` (`statTile` row) | ✓ (mp-journey owns order) | Three `.sectionTitle` tiles in one row: at AX sizes the captions broke word by word and "3 / 5" shrank to 70 %. They stack at accessibility sizes; same tiles, same order, each one VoiceOver element. | Done |
| `subpackageJourney/pages/landing` 玩法 mode tiles (一起玩 / 竞赛 / 单人) | `JourneyLandingViews.swift` (`JourneyModeTilesView`) | ✓ (tiles, rules below kept) | Two or three tiles in one row broke the mode name at AX sizes; they stack at accessibility sizes. Lobby tiles that cannot be chosen were disabled buttons, so VoiceOver said "dimmed, button"; they are now one plain combined element. Selectable tiles are unchanged (button, selected trait, haptic). | Done |
| city orientation finish › route replay counters + result sheet | `NativeR2/Motion/NativeR2RouteReplay.swift` | ✓ (time, distance, result, legs kept) | Time and distance (`.title2` bold) side by side were cut at AX sizes; they stack at accessibility sizes. The result sheet's 200 pt peek detent was fixed, so at AX5 it showed only the nav bar; it now scales with Dynamic Type (`@ScaledMetric`, capped at 360 pt, medium/large unchanged). | Done |
| 城市收购 quote metrics, 漫游 live secondary stats | `CityAcquisitionView.swift`, `RoamLiveSessionView.swift` | ✓ | Already `ViewThatFits` (row → stack). No change. | Checked |
| IM voice composer buttons, enrollment pills, passport history / creator content metrics, director recap metrics | `IMVoiceViews`, `NativeEnrollmentView`, `RoamPassportHistoryView`, `CreatorContentViews`, `ClubTopicDirectorMount` | ✓ | Full-width stacked buttons or `LabeledContent` rows (reflow by themselves). No change. | Checked |
| 发布 › 题目 preview (choice tiles) | `TemplatePlayerPreviewPager.swift` | ✓ (mp-publish owns order) | Result icon after a pick has no label, but the pager moves to the outcome page that speaks the result. No change. | Checked |
| map pin list, jigsaw / hangman tiles | `QuestifyDensityMap`, `NativeGameKitsC`, `PlayKitQuestoViews` | ✓ | Pin rows are one labelled element; puzzle tiles must keep rows × cols (done in runs 78–80). No change. | Checked |


Run 81, second part: fixed `.presentationDetents([.height(N)])` peek sheets on player screens (10 hits read).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| permission primer welcome card (location / camera / notifications) | `NativeR2/Motion/MotionR2Flows.swift` | ✓ (glyph, title, 为什么需要 button kept) | The 260 pt welcome detent cut the `.title3` title and pushed the button off screen at AX sizes. The detent scales with Dynamic Type (`@ScaledMetric`, capped at 560 pt); the detail step still opens at large. | Done |
| `subpackageJourney` free exploration stops sheet | `NativeR2/FreeExplore/NativeFreeExploreMapView.swift` | ✓ (next stop → progress → all stops kept) | 120 pt peek showed a sliver of the next-stop row at AX sizes. The peek scales with Dynamic Type (capped at 300 pt); tapping a map store still opens medium. | Done |
| 发布 › 编辑 › 地图 node card | `ProjectEditOverviewKit.swift` (`nodeSheet`) | ✓ (mp-publish owns order; name, address, 编辑节点 kept) | 180 pt detent hid the 编辑节点 primary button under the fold at AX sizes. The detent scales with Dynamic Type (capped at 420 pt); a large detent was added so the card can always open fully. | Done |
| city orientation run peek, `CYPlayerKit` fit sheet, city shield sheet | `CityOrientationRunView`, `DesignSystem/CYPlayerKit`, `CityKit/CityPropertySheet` | ✓ | Already scaled (`@ScaledMetric`) or fitted to the measured content height. No change. | Checked |
| city property sheet (420 pt), place-gone line (200 pt), nearby teams peek (64 pt) | `CityKit/CityPropertySheet`, `MPGap/PlayRoam/NearbyAndHistoryGapViews` | ✓ | 420 pt with a large detent fits the property header at AX5; the 200 pt sheet holds one wrapping line; the 64 pt nearby peek is the MP minimized bar (title only, drag up to read). No change. | Checked |


Run 81, third part: bottom action bars (`safeAreaInset(edge: .bottom)`, `MPBottomBar`, `CYFooterBar`) with side-by-side buttons and no AX switch (1 hit).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney` 战报 (journey report) bottom bar | `JourneyReportViews.swift` (`JourneyReportView`) | ✓ (mp-journey owns order; 结算 + 分享 kept) | Wrap-up and Share pills shared one row, so at AX5 each label wrapped inside a half-width capsule. They stack at accessibility sizes (same order). | Done |

## Run 82 (2026-11-29)
Merged `origin/ui/combined-r7` (clean) and the twin run's pushes. Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 81 Not done item: `safeAreaInset(edge: .bottom)` action bars on player screens (49 files read; the journey report bar was already fixed by the twin run 81 commit fda78c40e, kept theirs; full-width single buttons, composers and `CYAdaptiveButtonRow` bars are fine).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/topic` self-play-checkout ck__pay-row (total + 1 人, 去支付) | `TopicSelfPlaySheet.swift` | ✓ (consent, total + 1 人 left, pay button right) | Total (`numericTitle`) and the pay button shared one row, so at AX sizes the button title wrapped letter by letter. At accessibility sizes the total sits above a full-width pay button; default sizes unchanged. | Done |
| `.frame(maxHeight: N)` caps (22 player hits) | photo previews, hotspot editor, pass reveal frames, celebration share, album | ✓ | Every capped view is an image or frame animation, no scrolling text panel. No change. | Checked |
| `.bottomBar` toolbar items (10 player hits) | `PlayBranchHistoryView`, `WalkingNavigationView`, `InvoiceLaunchHistoryView`, `NativeFreeExploreBundleDetailView`, editor views | ✓ | System toolbar: buttons keep fixed height and show the Large Content Viewer on long press at AX sizes. No change. | Checked |
| 城市大富翁 board › map preview holdings capsule | `CityKit/CityBoardScreens.swift` (`mapModule`) | ✓ (map, capsule, stat strip, menu kept) | The capsule (持有 n / m · 今天 +x 积分) over the 220 pt map grew past the map at AX sizes. It repeats the 持有 stat and the 我的地盘 / 收租明细 rows (which VoiceOver reads), so its text is capped at xxxLarge. | Done |
| top overlays with text (43 hits read): play station 第 N 站 tag, night hint, companion bubble, deed card band, carousel badge | `CityOrientationPunchSheet`, `PlayExperienceView`, `PlayNavBubbleOverlay`, `CityDeedCard`, `CYGlassCarousel` | ✓ | Already capped or one-line capsules over full-width content (companion bubble is combined for VoiceOver); `DEBUG ART` tag is inside `#if DEBUG`. No change. | Checked |
| square detail comment bar, official event CTA, bank withdrawal review, profile edit, invoice titles, team invitation, character card, topic deck preview | `SquareDetailView`, `OfficialEventDetailView`, `BankWithdrawalView`, `ProfileEditView`, `InvoiceLaunchTitlesView`, `TeamHomeView`, `CharacterCardReadbackView`, `TopicTemplateDeckPreviewView` | ✓ | One full-width button per row, a vertical stack, or `CYAdaptiveButtonRow`. No change. | Checked |

## Run 83 (2026-11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 81/82 Not done items: `Toggle` / `Picker` / `Stepper` with `.labelsHidden()` (29 player hits: every one keeps a real label for VoiceOver, segmented pickers speak each segment; clean), then state shown only by a glyph swap (`x ? "checkmark.circle.fill" : "circle"`, star, heart, seal, lock; 26 hits with no trait / value nearby read). New catalog keys `a11y.value.on` / `off` / `done` / `notDone` (en + zh-Hans).

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney/pages/landing` 玩法规则 rows (提示 / 进度 / 计分 / 组队) | `JourneyLandingViews.swift` (`JourneyModeTilesView` rules `GroupBox`) | ✓ (rules under the tiles, MP order kept) | Whether a rule is on was only the filled vs empty circle; the combined row now speaks "On" / "Off" before the scope. | Done |
| 创作者工作台 › 问题单 flow stages (问题 → 原版 → 草稿 → 新版本 → 复测 → 关闭) | `CreatorMaintenanceViews.swift` (`stageRow`) | ✓ | Stage done / not done was only the glyph (and the retest row had no value at all); VoiceOver now says "Completed" / "Not completed", then the version detail. | Done |
| `pages/templatedetail` creator rehearsal › compare items | `TemplateCreatorRehearsalView.swift` | ✓ (mp-publish owns order) | Multi-select rows toggled a circle only; the picked rows now carry the Selected trait. | Done |
| 玩法 d20 check result, reasoning feedback (`pages/playkit`) | `NativeR2/Games/ChanceKits.swift`, `NativeR2/Games/NativeGameSortKits.swift` | ✓ | Success / failure text was system `.green` / `.orange` (below 4.5:1 on white) → `CYColor.successText` / `warningText`, as in the earlier status-text contrast pass. | Done |
| badge lock label, journey verdicts, friend star, ticket cleared tag, POI favorite, city receipt cards, compare / classify verdicts, dice crit chip, square bookmark action | `ProfileBadgesView`, `PlayJourneyContentViews`, `NativeFriendDirectoryView`, `TicketWalletView`, `RoamPOIActions`, `PlayRoamRound2Views`, `RoamSubpageParityViews`, `CityNeutralTaskView`, `CityOnsiteTaskView`, `CityArrivalEvidenceView`, `NativeGameKitsC`, `DiceD20View`, `SquareCloudFeedViews` | ✓ | The glyph swaps go with a text that already says the state (Locked / Passed / Starred / Favorited / Recorded …). No change. | Checked |
| `E3PostCard` like button (icon + count only, no "Like" label) | `ClubComponents.swift` | — | Used only by `DesignFixtures/E3Fixtures`, not a player screen. No change. `PlayExperienceView.stateRow` is unused. | Skipped |

## Run 84 (2026-11-29)

Merged `origin/ui/combined-r7` (fast-forward, clean). Sweep index is still build 8b103a0d8, so the `a11y-badges-ax5` re-read waits. No new coordinator a11y-dt finding. Worked the run 83 Not done item: custom selection lists / tab bars outside `CYTabs` / `Picker` whose selected state was only a glyph or fill (scripted scan of `Button` inside `ForEach` with a `x == y` selection test and no `.isSelected` / `accessibilityValue`: 10 hits read; `PlaySharedPlanLifecycleView` already uses `SharedPlanSelectionMark` with `.isSelected`, the `== nil` hits are guards, not selection).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/templatedetail` 试玩预览 choice question | `DiscoveryTemplateDetailParitySections.swift` | ✓ (mp-publish owns order; question → options → 完成 kept) | The chosen option showed only a tint checkmark, which VoiceOver read as "checkmark" and not as the selection. The option button now adds `.isSelected`; the glyph is hidden. Level C | Done |
| 发布 › 编辑 › 节点路线映射 (route mapping target list) | `ProjectNodeRouteMappingEditor.swift` | ✓ (scope → targets → reason → 确认 kept) | Same: the chosen target is now announced "Selected"; checkmark glyph hidden. Level C | Done |
| `pages/search` map explorer category filter | `MPGap/PlayerContent/SearchMapExplorerGapView.swift` | ✓ (mp-home owns order) | The toolbar filter menu only changed its icon fill when a category was on; VoiceOver now reads the active category name as the menu's value (empty when none). Level B | Done |
| expand / collapse buttons (scan) | `CityPropertySheet`, `EditorKitCards`, `MotionR2Flows`, `CYStepChecklist`, `PlayRouteMapView`, `ClubGovernanceViews`, `DiscoveryTemplateDetailView` | — | All 7 already speak an expanded / collapsed value or swap the button title (show / hide, more / less). Clean | Done |

## Run 84b (2026-11-29)
Twin run, same half hour. Worked the run 83 Not done item: custom tab / segment rows outside `CYTabs` missing `.isSelected` (scripted scan of `ForEach` tab rows and `x == y ? colour` styling in files with no `.isSelected`; 30 files read). Every selectable custom row found already carries the trait (`CityRoamRootView` layer chips) or is not a selector (lead-action pill styles, status chips, empty-state switch buttons, the settle progress dots which are an adjustable element). One layout bug found on the way.

| MP page | Native file | MP sections | Change | Status |
|---|---|---|---|---|
| 玩法 d20 check card, difficulty tiers (简单 / 普通 / 困难) | `PlayJourneyContentViews.swift` (`checkChips`) | ✓ (tier row under the skill, MP order kept) | The three tier capsules sat in one fixed `HStack`; the outer `ViewThatFits` only stacked the tier row against the advantage chips, so at AX sizes the capsules still ran off the card. The capsules now stack vertically when they do not fit one row (`ViewThatFits`, shared `tierCapsules`); VoiceOver still reads one "Difficulty: Medium" element. | Done |

## Run 85 (2026-11-29)
`origin/ui/combined-r7` already merged (up to date). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 84 Not done items: `TopicDetailView` sections, `ClubDetailView` tabs at AX5, fixed chip rows (`ForEach` text capsules in a plain `HStack`; 60 hits read). `TextField` placeholder-only scan dropped: a SwiftUI `TextField` title is its accessibility label and stays after typing.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/topic/index` 场次 (`sess`) rows | `TopicDetailView.swift` (session `Button` label) | ✓ (name / time / meeting / refund left, price / seats right; mp-home owns order) | At AX sizes the trailing price column squeezed the session name to a few letters per line; the row is now `AnyLayout` HStack → VStack (price + seats under the facts, leading-aligned). Level B | Done |
| `pages/topic/index` topic-beta block | `TopicDetailView.swift` (beta badge + note) | ✓ | Badge and feedback note stack at AX sizes instead of wrapping the note beside the badge. Level B | Done |
| `pages/club/detail` club-view-tabs at AX5 | `ClubDetailTabBar.swift` | ✓ | Already turns into a `.menu` picker at accessibility sizes. No change | Checked |
| `pages/coop` relation card venue tags | `CoopRelationCardDetails+Port.swift` | ✓ | Tag capsules were a plain `HStack` (run off the card in English / AX sizes) → `TemplateChipFlow` wraps them. Level C | Done |
| 城市大富翁 property sheet header tags | `CityKit/CityPropertySheet.swift` | ✓ | Status tags + district chip → `TemplateChipFlow` (wrap at AX sizes beside the close button). Level A | Done |
| `subpackagePass` pass store card covers | `MPPassEntries.swift` | ✓ | Up to three cover capsules → `TemplateChipFlow`, so each name is not squeezed to "…". Level B | Done |
| Home feed 通行证 store card (`r2-store`) | `MPPassEntries.swift` (`content`) | ✓ (title · meta · covers left, price + 去看看 right) | At AX sizes the price / go column goes under the title (`AnyLayout`), leading-aligned. Level B | Done |
| `playkit` theme backpack › 携带物品 rows | `PlayThemeBackpackView.swift` | ✓ | Quantity ×n and slot cost go under the item name at AX sizes instead of squeezing it. Level A | Done |
| trailing-value column scan (16 files without an AX switch) | `RegistrationSheetView`, `OfficialEventDetailView`, `VideoBountyView`, `CooperationInviteDetailView`, `IMDriftEntries`, `JourneyFeedbackSheet` … | — | Inside `LabeledContent` (system reflow at AX sizes) or a single control column. No change | Checked |
| `pages/square/detail` post head 关注 (`.gz`) | `SquareComponents.swift` (`SquarePostContent`) | ✓ (avatar · name · time · 关注 kept) | At AX sizes 关注 moves under the post head so the author name is not squeezed beside the avatar. Level B | Done |
| `pages/club` detail › 期次 share rows | `ClubEditionsShareSection.swift` | ✓ | 分享 goes under the edition name + date at AX sizes (`AnyLayout`). Level B | Done |
| small button beside text scan (9 player files) | `TeamOrientBoardView` (spinner), `ClubManagementView` (buttons only), `InGameChannelEntryViews` (has AX switch), `ClubGapRound4Views` (club admin, short labels) | — | No squeeze. No change | Checked |
| chip-row scan, rest (stars, dots, avatar piles, horizontal `ScrollView` chips, equal-width stat cells, `ViewThatFits` rows) | `PlayKitPersonalForms`, `StoryRuleEditorView`, `EditorKitResults`, `JourneyLandingViews`, `RoamHomeTabsView`, `ClubGovernanceViews`, `PassMarketViews`, `NearbyTeamViews`, review composers … | — | Scroll horizontally, are glyph-only, or already switch layout. No change | Checked |

## Run 86 (2026-11-29)
Merged `origin/ui/combined-r7` (it carried a stale conflict block in this receipt from the run 81/82 merge; removed the markers and the superseded HEAD half). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 85 Not done item: `HStack` rows with `Spacer()` then a bordered / prominent `Button` beside text, in player files with no AX switch (scripted scan, 5 hits read).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/mine` 帖文处置与申诉 appeal form | `SettingsPostGovernanceView.swift` (`appealArea`) | ✓ (reason → count → 取消 / 提交 kept) | Count, Cancel and Submit shared one row, so at AX sizes 提交 wrapped inside its capsule. They stack at accessibility sizes (same order). Level B | Done |
| 发布 › 编辑 › 主题音频 field | `MPGap/AccountPublish/ProjectThemeAudioField.swift` | ✓ (title, 移除, 上传/替换 kept) | Two bordered buttons beside the title squeezed it to a few letters at AX sizes; they go under the title at accessibility sizes. Level A | Done |
| other hits | `CameraKits` (icon-only prev/next + frame count), `ClubGapReferenceSettlementView` (merchant settlement, out of scope), `ClubGapRound4Views` (club admin voucher row, short labels) | — | No squeeze or out of scope. No change | Checked |
| `Menu` / `Picker` beside a title scan (2 hits) | `ExternalGameImportView` (44 pt icon circles), `StoryRuleEditorView` (`cyAdaptiveSegmented` turns into a menu at AX sizes) | — | Clean. No change | Checked |

## Run 87 (2026-11-29)
Merged `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 86 Not done item: `.toolbar` `.principal` custom title views (scripted scan of player files, 6 hits read).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| 发布 / 编辑 sheets (EditorKit sheet header: eyebrow + title) | `EditorKitSheet.swift` (`EditorSheetNavigationTitle`) | ✓ (eyebrow above title kept) | The principal slot has the bar's fixed height, so eyebrow + a two-line headline was clipped top and bottom at AX sizes. Capped at xxxLarge like the system inline title, one line each at accessibility sizes, Large Content Viewer on long-press; VoiceOver reads eyebrow + title as one header (the header trait was on the title only). Level C | Done |
| `pages/im` 频道 › 历史消息 title | `NativeChannelHistoryView.swift` (principal `VStack`) | ✓ (历史消息 + conversation name kept) | Same clipping: one line each, capped at xxxLarge, Large Content Viewer. Level B | Done |
| other hits | `MessagingHistoryView` (run 77), `ClubChannelMessagingView` (run 77), `CityOrientationTeamLobbyView` (`cyAdaptiveSegmented` turns into a menu at AX sizes), `CooperationDirectoryViews` (merchant, hidden zero-size title) | — | Clean or out of scope. No change | Checked |

### Run 88 (2026-11-29)
Branch up to date with `origin/design/r3-a11y` (run 87); merged `origin/ui/combined-r7` (up to date). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 87 Not done item: `.safeAreaInset(edge: .top)` headers that hold text (14 hits read; route replay counters, city run controls (icon-only), offline banner, WeChat note, passport / received-stamp open bars, catalog header and template section bar already wrap or stack).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/play/index` 带领行进条 (`.leadbar`) | `MPGap/PlayRoam/PlayLeadBar.swift` | ✓ (到场 n/N · chapter, 队长带领中 / 队长带队中, ended line kept) | Both texts were `lineLimit(1)` in one row, so at AX sizes "到场 3/5 人 · chapter" and the leader note truncated to a few characters on the play screen. At accessibility sizes the bar stacks (status line up to 3 lines, role note under it, up to 2); default sizes unchanged. Level B | Done |
| `pages/searchmap/index` location-denied banner | `MPGap/PlayerContent/SearchMapExplorerGapView.swift` | ✓ (notice + 去设置 kept) | Label + `Spacer` + button in one row squeezed the notice word by word at AX sizes. Stacks at accessibility sizes, notice wraps. Level C | Done |


### Run 89 (2026-11-29)
Merged `origin/ui/combined-r7` (38 commits, clean). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 88 Not done item: `.overlay(alignment: .top/.bottom/…)` capsules over map screens that hold text (scripted scan of 358 map-related player files, 30 overlay hits read).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/roam/index` fog map (已探索 n% · n 待确认 chip) | `RoamFogMapView.swift` (`CYFogCoverageBadge` overlay) | ✓ (coverage chip kept, top-trailing) | Four texts in one capsule with a 36 pt min height ran past the screen edge at AX5 over the map. Capped at xxxLarge with Large Content Viewer on long-press (same as the map weather chip). Level A | Done |
| `subpackageRoam` live roam map (same chip) | `RoamLiveFogHost.swift` (`RoamLiveFogBadge`) | ✓ | Same cap + Large Content Viewer. Level A | Done |
| `subpackageRoam` live roam 新区域已点亮 toast | `RoamLiveSessionView.swift` (`CYRevealToast` overlay) | ✓ (toast kept, transient, VoiceOver label + `.updatesFrequently` kept) | One-line toast ran off both edges at AX5. Capped at xxxLarge. Level A | Done |
| 城市地图 › 地点已下线 sheet | `CityKit/CityPropertySheet.swift` (`CitySheetHost` gone-place branch) | ✓ (icon + 这个地点已经不在地图上了 kept) | One fixed 200 pt detent clipped the icon and two-line text at AX sizes. Detent is now `@ScaledMetric(relativeTo: .body)` (200 at default). Fixed-height detent scan: property 420 pt (+ `.large`), shield (fits content), nearby 64 pt peek (+ medium / large), orientation run / edit overview peeks (+ medium / large) clean. Level A | Done |
| other hits | `PlayExperienceView` night hint (wraps, announced) and coupon toast (wraps, combined button), `MapWeatherLayer` chip (capped at AX3), `CityBoardScreens` holdings capsule (run cap), `CityRoamRootView` drawer, `RoamMapHomeView` panel (coordinator-settled), pin / badge corner overlays (glyphs) | — | Clean. No change | Checked |

Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 89 Not done item (`.frame(width: N)` side columns beside text: 21 hits read) and a Reduce Motion sweep of looping motion.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| fixed-width columns beside text | `ClubChannelMessagingView` sidebar (regular width only), `ClubRosterCardKit` progress bar (count text beside it wraps), `WelcomeFeatureRow` glyph column, icon columns in Roam history / subpages / editor fields, share-image renders (340 / 360, off screen) | — | Text columns all flexible; fixed widths hold glyphs only. `E3LocationCard` (240 pt) and `E3MonthGrid` are design-fixture only (month grid already capped). No change | Checked |
| Reduce Motion: `repeatForever` loops (14 player hits) | badge turntable, publish mounts drift, motion mesh, fog-map pulse, AI presence ring, `CYRoamKit` / `CYSignature` / `CYThemeEdge` / `CYPassVerified` / `CYExploreKit` / `CYOnboarding` / `CYPurchaseMotion` | — | Every loop starts behind a Reduce Motion guard (in the view or at the caller, e.g. `AIGuidePresenceMark`). SF Symbol effects (`.bounce` / `.pulse` / `.variableColor`, 6 files) adapt to Reduce Motion by the system. `TimelineView(.animation)` fog layer: shimmer off under Reduce Motion, wipes bake at once via `CYRevealChoreographer` (crossfade only). `TimelineView(.periodic)` hits are countdown / clock ticks (no motion). No change | Checked |
| 静默表演 (silent order) clock, Native R2 kit and legacy kit | `NativeR2/Games/NativeGameSortKits.swift` (`NativeGameSilentOrderClock`), `PlayKitLegacyViews.swift` | ✓ (mm:ss clock + 已表演 kept) | VoiceOver read the "05:12" stopwatch digit by digit and never knew it was live. Now "Performed, 5 minutes, 12 seconds" (`Duration` wide units, follows the app locale) with `.updatesFrequently`. Level A | Done |
| 背包 0 血 recovery countdown | `PlayThemeBackpackView.swift` (`zeroRecovery`) | ✓ | 1 s countdown text gains `.updatesFrequently` (the catalog line already speaks "About n min n s left"). Level A | Done |
| other 1 s `TimelineView` ticks | registration block reason / pay button, team pool timer, auth resend cooldown, team progress | — | Not countdowns read as clocks (state refresh, or a button whose label updates); clean | Checked |

### Run 91 (2026-11-29)
Merged `origin/ui/combined-r7` (73 files, clean). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 90 Not done item: `Slider` / `Stepper` values that VoiceOver reads without a unit (37 player hits read).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| 发布 › 图片裁剪 (zoom) | `TemplateImageCropView.swift`, `ProjectNodeImageCrop.swift`, `ProjectTopicMediaHost.swift` | ✓ (horizontal / vertical / zoom kept) | A 1…4 zoom slider was read as a share of its range ("33%" at 2×). Value now spoken as the zoom ("200%", locale percent). Level C | Done |
| 模板 › 扫码 AR 叠加比例 | `TemplateScanResponseEditor.swift` | ✓ | 20…100 scale slider read "50%" at 60. Value now the real percent. Level C | Done |
| 模板 › 传感器试玩 (compass / loudness) | `TemplateSensorRehearsalView.swift` | ✓ (target, bearing, accuracy, peak kept) | Bearing / accuracy sliders read as range percent; now "45 degrees" (`Measurement<UnitAngle>` wide, follows locale). Peak reads the shown "0.10" instead of "10%". Level C | Done |
| `pages/play` 背包 › 丢弃持有物资 | `PlayThemeBackpackView.swift` | ✓ | Stepper label "name · 2 / 5" read "slash". Label = item name, value "2 of 5" (`a11y.value.ofTotal`). Level B | Done |
| `pages/play` 结算 › 放弃奖励 | `PlayRuntimeGapViews.swift` | ✓ | zh label "放弃 x：2 / 本次共 5 件" read "斜杠". Label "放弃 x" / "Give up x", value "2，共 5". Level B | Done |
| hidden-label pickers / empty-title fields | `Picker` / `DatePicker` with `.labelsHidden()` (label closure kept for VoiceOver), `TextField("")` in channel search / recall reason / preset fields / `CurA11y` (all carry `.accessibilityLabel`) | — | Clean. No change | Checked |
| other hits | audio scrubbers (`NR2StoryAudioTransport`, `OwnMediaAudioPreviewView`: spoken time), estimate wheel stepper (unit in label), photo-frame opacity (0…100 = percent), cooperation rating (already "n of 5"), creator / editor steppers (label carries the value), price slider (spoken ¥), d20 / runtime value steppers | — | Clean. No change | Checked |

## Run 92 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 91 Not done item: `Menu` labels that show a bare value with no noun (scripted scan of `Menu { } label: { }` in player files without an accessibility label: 65 closures read, most are menu items or verb labels).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/index` 首页 › 城市选择 | `HomeSearchTabParityViews.swift` (hero city `Menu`) | ✓ (locate + manual list kept) | VoiceOver said only "Hangzhou, button". Label is now "City" / "城市" (`official.city`), value the selected city. Level B | Done |
| 物品卡 › 分类筛选 | `ObjectCardViews.swift` (`categoryToolbar`) | ✓ (MP category icons kept) | Toolbar menu said only the category ("Electronics"). Label "Category" / "分类" (`objects.category`), value the current category. Level B | Done |
| other `Menu` labels | ticket switcher, audio speed ("Speed 1.5×"), appeal / dispute entries, save / submit menus, language, country code, D20 attribute summary, route stop menu, search "more ways" | — | Each label already names what it changes. No change | Checked |

## Run 93 (11-29)
Merged `origin/ui/combined-r7` (74 files, clean). Sweep index is still build 8b103a0d8 (already read), no new coordinator a11y-dt finding. Worked the run 92 Not done item: per-row ⋯ menus whose VoiceOver label is a generic verb repeated on every row (scan of `ellipsis` menus with a per-row accessibility identifier: 7 hits read).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageMember` 我的项目 list (row ⋯ ops sheet) | `MyProjectTabViews.swift` (`MyProjectRowMoreButton`) | ✓ (ops menu kept) | Every row's ⋯ read "More" (zh "项目操作"), so the rotor's button list was a column of identical names. Label is now "More options for <project title>" / "<title>，更多操作" (new key `a11y.label.moreFor %@`). Level B | Done |
| `pages/template` 我的节点玩法 card ⋯ | `TemplateAuthoringMineView.swift` | ✓ (上架/下架 + 删除 kept, destructive last) | ⋯ read "More" on every card; now names the template. Level C | Done |
| `pages/square` 详情 › 评论 ⋯ (屏蔽) | `SquareDetailView.swift` (`commentMoreLabel`) | ✓ (inline like / 回复 / 举报 / 删除 kept) | ⋯ read "Actions" on every comment; now names the comment author (falls back to "Actions" without a nickname). Level B | Done |
| `subpackageMember` 常用出行人 (编辑 / × beside each row) | `ProfileParticipantsView.swift` | ✓ (inline 编辑 and × kept, MP pages/address) | Both buttons read "Edit" / "Delete" on every participant. Each now carries the participant's name as its value ("Delete, Mia Chen"; unnamed → the 未命名 copy). Level C | Done |
| 群投票 › 选项 (remove option) | `GroupPollViews.swift` | ✓ | "Remove option" repeated per row; value is now the option's text. Level C | Done |
| `pages/team/detail` 成员 › 移出 | `TeamComponents.swift` (`TeamMemberRow`) | ✓ (avatar, name, role, trailing 移出 kept) | "Remove" repeated on every member row; value is now the member's name (unnamed → 未命名队员 copy). City lobby member removal is a swipe action on the named row (clean). Level B | Done |
| other hits | 同行邀请 row ⋯ ("Invitation options", row number + name read first), favourite removal ⋯ (post body read first), ticket lineup disclosure, rank scope sheet rows, toolbar ⋯ (one per screen) | — | Clean. No change | Checked |

## Run 94 (2026-11-29, half-hourly)
Merged `origin/ui/combined-r7`. Sweep index still build 8b103a0d8 (02:51Z), no new coordinator finding for this lane. Run 93 candidate: icon-only `.swipeActions` buttons: every swipe action in the player area carries a text label (`Label`/`Button("key")`), clean. Then the `.onTapGesture` without button trait scan (37 hits): settle tap-to-skip, level-up and badge moments are skip gestures (moments resolve under Reduce Motion / VoiceOver and keep their buttons), map pickers carry `.allowsDirectInteraction`, settings player code has its own action. One fix:

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/play` 结算 › 获得勋章 deck / medal moment | `DesignSystem/CYMedalStack.swift` (`CYMedalDeck`, `CYMedalScreen`); used by `PlayExperienceView.swift:2083` | ✓ (earned count, front medal + name + subtitle, page dots kept) | Tap / swipe cycles medals but the dots are hidden, so VoiceOver heard only the front name with no position. Deck was a `.contain` container, so its button trait, hint and action never reached a focusable element; it is now one combined element "name, subtitle, button, 2 of 5, next medal hint" and activating advances. Full-screen stack gets the same value + hint. Level B | Done |
| `pages/play` 判定 (通过 / 失败 / 时间到 overlay after each step) | `DesignSystem/CYPlayVerdict.swift` (`CYPlayVerdictOverlay`) | ✓ (stamp / mark, word, verdict text, up to 3 images; tap anywhere continues, MP has no button) | The overlay was a `.contain` container carrying the label, button trait, hint and continue action, which VoiceOver never focuses; on a win with no text every child is hidden, so nothing was focusable and the player could not hear the result or continue. Now one element: "Passed / Wrong / Time's up", value = the verdict text, button + modal traits, double-tap and two-finger scrub (escape) continue. Images stay visible (their "image n" labels were the only loss). Level A (play loop) | Done |

## Run 95 (2026-11-29, hourly)
Merged `origin/ui/combined-r7` (clean). Sweep index still build 8b103a0d8 (02:51Z), no new coordinator finding for this lane. Run 94 candidate: finish the `.contain` + label / trait / action scan. `SearchMapOfflineBanner` (message, cache time and Retry are each focusable; Retry carries the value + hint): clean. `E1TicketCard` hint is about the decorative tilt / shine only: clean. `PersonalLocationShareView` request rows (each child readable, buttons labelled): clean. `CityPropertySheet` host (`.isModal` + escape on the sheet container is the intended use): clean. `SessionOfflineRetrySupport`: no longer in the tree. Two fixes:

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/play` 提示弹窗 › 全队共享 (team run hints) | `TeamPoolHintSection.swift` | ✓ (title + team score, hints / skips left, solved, team timer, hint card, use hint / team skip, notices) | The "first solve advances the team · shared hints, skips, timer, one team score" explanation was a hint on the `.contain` section, which VoiceOver never focuses, so it was never heard; it now sits on the 全队共享 heading. The counts row (hints left · skips left · solved) and the Use hint / Team skip pair stack vertically at accessibility sizes (same order), so long English labels don't squeeze into three columns. Level A (play loop) | Done |
| Request reference row (error states on pay, team pool, payout, participants) | `RequestReferenceRow.swift` | ✓ (label, reference, copy) | Label and reference were two VoiceOver stops ("Request reference", then the bare code); now one element "Request reference, <code>", copy stays its own button. Level C | Done |

## Run 96 (2026-11-29, half-hourly)
Merged `origin/ui/combined-r7` (clean). Sweep index still build 8b103a0d8 (02:51Z), no new coordinator finding for this lane. Run 95 candidate: `DisclosureGroup` labels (57 hits, player files read: free-explore / city-orientation done sections, hint receipt, chapter transcript / speaker / optional reading, bundle notices, roster card, channel invite rules, compat details are stable, distinct labels; clean). Three fixes:

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `scene-play-activity-detail` ticket__more (查看阵容与截止时间 / 收起阵容) | `ActivityTicketRegistrantRows.swift` | ✓ (ticket card, then the toggle opening description, 报名截止, lineup; visible MP copy swap kept) | The visible label swaps to "Hide lineup" when open, so VoiceOver said "Hide lineup, expanded" (state twice) and every ticket's toggle had the same name. Spoken label is now stable "Lineup and deadline, <ticket name>"; the disclosure trait still says expanded / collapsed. Level B | Done |
| `pages/play` 已完成章节 (history cards) | `PlayCompletedHistorySection.swift` | ✓ (read-only chapter cards after the live chapters) | Every card read "Completed chapter" with nothing to tell them apart; each now adds its position ("1 of 3", `a11y.value.ofTotal`). Level B | Done |
| Roam place note › 资料来源 (copy link per source) | `RoamNearbyParityExtras.swift`, `NativeR2/MapHome/RoamMapHomePlaceNote.swift` | ✓ (来源 N link + copy, MP `copyEntrySource`) | The copy button read "Copy source link" on every row; its value is now "Source N". Level C | Done |


## Run 97 (2026-11-29, hourly)

Merged `origin/ui/combined-r7`. Sweep index still build 8b103a0d8 (a11y sheets already read in earlier runs). No open coordinator finding for this lane.
Not done item: `ShareLink` with a generic "Share" label repeated per row (54 player `ShareLink`s read; 3 repeat per row, the rest are one per screen, toolbar items or already carry the item name).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/square` feed (`cy-post-card` 分享) | `SquareXcxPostCard.swift` | ✓ (like · comment · share counters kept) | Every card's share button read "Share"; its value is now the author's nickname. Level B | Done |
| `pages/club` detail › 帖文 (转发 / 分享 per post) | `ClubCommunityViews.swift` (`ClubCommunityPostTile`) | ✓ (repost, share, ⋯ kept) | Icon-only Repost and Share repeated on every post; both now carry the author's nickname as their value. Level B | Done |
| `subpackageMember` 我的收藏 (mylike 分享) | `AccountCollectionFavoritesView.swift` | ✓ (share + ⋯ removal kept) | "Share post" on every favourite; value is now the author's nickname. Level C | Done |
| `pages/mylike` topic cards (分享 + topicUnlike heart) | `AccountCollectionFavoritesView.swift` | ✓ (share, unlike heart kept) | Share and Unlike repeated on every topic card; both now carry the topic name as their value. Level C | Done |
| other `ShareLink`s | topic hero, square detail, route / invite / club toolbars, finish summaries, place card, badge / medal share | — | One per screen with a specific label. Clean | Checked |

## Run 98 (2026-11-29, half-hourly)

Merged `origin/ui/combined-r7`. Sweep index still build 8b103a0d8; no open coordinator finding for this lane.
Not done item: per-row like / favourite / bookmark / rating toggles missing `.isSelected` or a named value (ternary-glyph scan over player views, 17 hits). Live player hits are clean: square card / detail, roam nearby, journey report already carry a value or trait; roam POI favourite, gap node favourite and square bookmark switch the verb label (Favourite / Unfavourite); review stars (`ContextualReviewComposer`) have per-star labels + `.isSelected`; star meters (character sheet, activity reviews) are hidden or read "n of 5". `E3PostCard` (count-only like label) is fixture-only, and `ContextualReviewStarAndPhotoComposerView` / `RoamPOIDetailGapSections` (MPGap) have no caller, so not edited.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney` explore completion (stamps / awards lists) | `ExploreCompletionView.swift` | ✓ (stamps then awards, MP order kept) | Each stamp row (title · collected · time) and award row (title · amount · time) were three separate VoiceOver stops; each row is now one combined element. Level C | Done |

### Run 99 (11-29)
Merged `origin/ui/combined-r7`. Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 98 Not done item:
`ForEach` rows built as a bare `VStack`/`HStack` of 2+ `Text`s with no `.combine` (scripted scan, 55 hits; internal/creator/merchant
files and rows holding buttons, pickers or long selectable clue text skipped). 10 player rows now read as one VoiceOver element each.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackagePass` bundle voucher units | `BundleVoucherView.swift` | ✓ | unit code · status · valid-to = one stop per unit | Done |
| club rules (`pages/club` rules) | `ClubContextualViews.swift` | ✓ | rule title + body = one stop | Done |
| `subpackageJourney` narrative log | `JourneyNarrativeView.swift` | ✓ | log text · date · HP · luck = one stop | Done |
| `pages/playkit` compare | `PlayCompareView.swift` | ✓ | marked item side · time · text · id = one stop | Done |
| free-explore redeemed fragments | `NativeFreeExploreMapView.swift` | ✓ | fragment name + text = one stop | Done |
| play evidence cards | `PlayExperienceView.swift` | ✓ | card title + text = one stop | Done |
| team backpack trade rows | `PlayTeamBackpackView.swift` | ✓ | status · station · give · take = one stop | Done |
| theme backpack plans | `PlayThemeBackpackView.swift` | ✓ | plan title · phase · teams = one stop | Done |
| member earnings month rows | `WalletCommerceViews.swift` | ✓ | reason · day · amount = one stop | Done |
| personal location share | `PersonalLocationShareView.swift` | ✓ | owner · mode · coords · times = one stop | Done |

### Run 100 (11-29)
Merged `origin/ui/combined-r7` (37 files, clean). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 99 Not done
candidate: `Text` + `Image` status rows with no `.combine` (scripted scan of short `HStack`s holding one SF Symbol + one `Text`: 3 hits, the
Home "More ways to play" menu label and a creator rule editor need nothing) and ternary status glyphs inside a `.combine` container that also
sets a value (glyph read twice): 3 hits, the journey landing rule and activity wizard steps use `Label` (icon silent), the third is creator-side.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/playkit` bingo board | `PlayKitDecisionProgressViews.swift` | ✓ | cell glyph hidden; VoiceOver no longer says "checkmark circle fill" before the Filled / Empty value | Done |

### Run 101 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 100 Not done
candidate: non-ternary `Image(systemName:)` inside `.combine` containers that is neither a `Label` icon nor hidden (scripted scan, 31 hits;
`Label` icons, hidden glyphs, glyphs with their own label and `App/DesignSystem` (K26) skipped). 3 glyphs were spoken by VoiceOver as their
symbol name inside a row or card that already says the same thing in words; now hidden.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney` settle share card | `JourneyReportViews.swift` (`JourneyShareCard`) | ✓ | rosette art hidden; the card reads title · nodes · score · rank only | Done |
| `pages/playkit` timed challenge result | `PlayKitTimedChallengeView.swift` (`PlayTimedResultCard`) | ✓ | outcome glyph hidden; the headline ("Right on target" / "So close") already states the outcome | Done |
| topic detail merchant cards | `MPGap/PlayerContent/TopicRouteMapAndTeamsSection.swift` | ✓ | trailing chevron hidden inside the button label (the button trait already says it opens) | Done |

Follow-on scan: trailing `chevron.right` / `chevron.forward` glyphs inside `Button` labels that also hold text, not hidden (16 player hits;
month-stepper / next buttons with their own `accessibilityLabel` are fine; `RoamBrowserView` is coordinator-settled → For other lanes;
`TemplateAuthoringMineView` / `ProjectDraftStoryPreviewView` are creator-side). 9 buttons no longer append the symbol name after their title.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| city roam root "All" link | `CityKit/CityRoamRootView.swift` | ✓ | chevron hidden | Done |
| city board "more" links | `CityKit/CityBoardScreens.swift` | ✓ | chevron hidden | Done |
| settings search results (roam / close account) | `SettingsView.swift` | ✓ | chevron hidden | Done |
| `pages/index` shelf header action | `HomeSearchTabParityViews.swift` | ✓ | chevron hidden | Done |
| UGC safety contact support | `UGCSafetyComponents.swift` | ✓ | headphones + chevron hidden; reads "Contact support" | Done |
| play roam nearby-city strip | `MPGap/PlayRoam/PlayRoamRound4Views.swift` | ✓ | chevron hidden | Done |
| settings become club host | `SettingsAccountEntries.swift` | ✓ | chevron hidden | Done |
| settings location / compliance rows | `AccountComplianceViews.swift` | ✓ | chevron hidden | Done |
| `pages/play` session node list | `PlaySessionView.swift` | ✓ | chevron hidden | Done |

### Run 102 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 101 Not done
candidate: leading / inline decorative SF Symbols inside text `Button` labels that are not `Label`s (scripted scan of `Button` / `label:`
closures holding an `HStack` with an unhidden `Image(systemName:)` beside a `Text`; 6 hits, `ClubProfileChoiceEditor` is a ternary
selection mark with its own value, `MerchantR1Kit` is deferred-merchant). 4 files: VoiceOver no longer reads the symbol name before or after the title.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney` landing claim button | `JourneyLandingViews.swift` | ✓ | claimed checkmark hidden (the dimmed button title already says it) | Done |
| `subpackageJourney` rank board "More" scope | `JourneyReportViews.swift` | ✓ | `chevron.down` hidden; reads "More" / the chosen scope | Done |
| follow button (friends / followers / club members) | `ClubComponents.swift` (`E3FollowButton`) | ✓ | checkmark / mutual arrows / clock hidden; the title (Following / Mutual / Requested) carries the state | Done |
| map public layer item cards | `MapPublicLayerSectionView.swift` | ✓ | type symbol + trailing chevron hidden; the card already reads the type title and status chip | Done |

### Run 103 (11-29)
Merged `origin/ui/combined-r7` (clean). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 102 Not done
candidate: `LabeledContent` pairs inside combined `VStack` rows (scripted scan of `LabeledContent` followed by `.accessibilityLabel` /
`.accessibilityValue` / `.combine`, 60 hits): clean, every explicit label / value replaces rather than repeats (privacy consent, project
evidence, member attributes, wallet income sources). Follow-on: pages without a row (`PlayHUD`, `PlayHelpLadderPanel`, `NativeStampAlbumView`,
`ClubPublicActivityListView`, `MessagingComponents`, `LoginView`): one real gap, then the same gap in catalog strings whose en value is
"%lld/%lld" or "%lld / %lld" (VoiceOver reads "slash" / "斜杠", or "3/6" as a date). 9 player files now speak "3 of 6" / "3，共 6".

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/play` HUD 下一站 card | `PlayHUD.swift` (`PlayHUDNextStopCard.spoken`) | ✓ | combined label read "Clues 3 slash 6" → `playHUD.a11y.clues` ("Clues: 3 of 6" / "线索 3，共 6"). Checked: arrow 44 pt scaled + hidden, clock position spoken, Reduce Motion on arrow; hint / team / backpack labelled; help ladder receipt toggle has expanded value. Level A | Done |
| `pages/playkit` image guess clue count | `PlayKitNewGameForms.swift`, `NativeR2/Games/NativeGameKitsC.swift` | ✓ | "Clues 2/5" → "Clues revealed: 2 of 5" | Done |
| team / theme backpack load | `PlayTeamBackpackView.swift`, `PlayThemeBackpackView.swift` | ✓ | "3 / 8 slots" → "3 of 8 slots used" | Done |
| `pages/playkit` preference calibration | `PlayPreferenceViews.swift` | ✓ | "Calibration 2 / 6" → "Calibration, step 2 of 6" | Done |
| `pages/square` play-share card subtitle | `SquareXcxPostCard.swift` | ✓ | "In progress · 3/6 done" → "In progress, 3 of 6 done" | Done |
| team pool hints / skips (row, board, hint text) | `TeamPoolHintSection.swift` | ✓ | "Hints 2/3", "Skips 1/2" → "Hints left: 2 of 3", "Skips left: 1 of 2" (3 sites + the use-hint button hint) | Done |
| `subpackageJourney` post-game feedback counter | `JourneyFeedbackSheet.swift` | ✓ | "120 / 500" → "120 of 500 characters" | Done |
| nearby teams "mine" member count | `NearbyTeamMapViews.swift` | ✓ | "3/5 joined" → "3 of 5 joined" | Done |
| Pages audited, no change | `PlayHelpLadderPanel.swift`, `NativeR2/FreeExplore/NativeStampAlbumView.swift`, `ClubPublicActivityListView.swift`, `MessagingComponents.swift`, `LoginView.swift` | ✓ | glyphs hidden or `Label` icons, chevrons hidden, rows 44 pt with `contentShape`, brand mark labelled once, no fixed text sizes | Done |

### Run 104 (11-30)
Rebased onto `origin/design/r3-a11y`, merged `origin/ui/combined-r7` (11 other lanes' receipts conflicted on appended runs; kept both sides). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 103 Not done list: the remaining player "n/N" counters. Each visible text is unchanged (MP copy); VoiceOver now gets a spoken "n of N" label (7 new Localizable keys, 1 new BundleCommerce key, 2 reused).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| nearby teams, leader card | `NearbyTeamViews.swift` | ✓ | "You lead · 3/5 joined" → "You lead, 3 of 5 joined, room for 2 more" | Done |
| publish crop (multi-image) | `MiniCropView.swift` | ✓ | progress label → "Crop, image 2 of 3"; the nav title copy stays (system-read) | Done |
| ticket pass sheet pager | `TicketPassSheet.swift` | ✓ | "Swipe to switch · 2/4" → "…, ticket 2 of 4" | Done |
| `pages/play` team lead bar | `MPGap/PlayRoam/PlayLeadBar.swift` | ✓ | arrived "3/5 on site" → "3 of 5 on site"; ended "finished 4/6" → "4 of 6 stops" | Done |
| `pages/team/detail` orient summary | `TeamOrientBoardView.swift` | ✓ | "4/6" → "4 of 6" | Done |
| channel chain joined | `NativeChannelChainView.swift` | ✓ | limited "3 / 10" value → `a11y.value.ofTotal` | Done |
| club host apply cert photos header | `ClubHostCertImagesSection.swift` | ✓ | "(2/9)" → "2 of 9 added" | Done |
| director broadcast length | `PlayDirectorBroadcastForm.swift` | ✓ | "120/200" → `mp.feedback.count.a11y` ("120 of 200 characters") | Done |
| bundle appeal evidence count | `BundleAppealView.swift` | ✓ | "Evidence attached 1/3" → "Evidence attached: 1 of 3" | Done |
| `ClubGapApplyCertImagesSection` | `MPGap/Club/ClubGapRound4Views.swift` | — | no caller; not edited | Skipped |

### Run 105 (11-30)
Merged `origin/ui/combined-r7` (11 other lanes' receipts conflicted; took combined's version of those files, this lane does not own them). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 104 Not done item: month/day "n/n" dates. The visible text is unchanged (MP copy); in en VoiceOver read "12/5" as "12 slash 5", now it hears "December 5" (zh already read 12月5日, now the same date style). New helper `PageTemplateVoiceOver.monthDay(month:day:)` (wide month + day, UTC so the wall date never shifts); 2 new Localizable keys.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/member` 票夹 card tag (未开始) | `TicketWalletView.swift` (`TicketWalletCardTag`) | ✓ | "Starts 12/5" → spoken "Starts December 5" (`ticketWallet.tag.startsOn.a11y`) | Done |
| `subpackageRoam` session list route name (date fallback) | `RoamSubpageParityViews.swift` (`RoamSessionRouteNameText`) | ✓ | "City roam footprints, 12/5" → "…, December 5" (`roamSub.w208.session.route.date.a11y`) | Done |
| `pages/im` inbox row time (older than a week) | `IMInboxViews.swift` (`IMInboxTimeLabel`) | ✓ | "12/5" → "December 5" | Done |
| chat history / channel history date divider | `IMInboxViews.swift` (`IMChatDividerLabel`, used by `MessagingHistoryView`, `NativeChannelHistoryView`) | ✓ | "12/5 2:00 PM" → "December 5 2:00 PM" | Done |

### Run 106 (11-30)
Merged `origin/ui/combined-r7` (10 other lanes' receipts conflicted; took combined's version, this lane does not own them). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 105 Not done items:
- `OfficialPrivateFactsText.window` (official inbox row `OfficialPrivateViews.swift:53`, invite action window `OfficialActionViews.swift:276`): the visible "12/5 2:00 PM (Beijing time) — 12/6 …" stays (MP copy); VoiceOver now hears "December 5, 2:00 PM, Beijing time to December 6, …" (zh "12月5日 14:00至…") instead of "12 slash 5 … dash". New `OfficialPrivateFactsText.spokenWindow` + 2 Localizable keys (`official.w206.window.time.spoken`, `official.w206.window.range.spoken`).
- `MiniCropView` nav title "Crop 2/3": won't fix here. `navigationTitle` has no separate spoken label, and the in-page counter (`MiniCropView.swift:127`) already speaks "Crop, image 2 of 3"; changing the visible copy belongs to mp-publish (`tools/build_publish_parity_localizations.py` pins it).

### Run 107 (11-30)
Merged `origin/ui/combined-r7` (mp-states receipt conflicted; took combined's version). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 106 Not done: pages in the area without a row. New scan: informational text drawn in the SwiftUI `.tertiary` hierarchical style (`tertiaryLabel`, about 2.3:1 on white / grouped background, below the 4.5:1 text minimum and the 3:1 large-text minimum). Scripted over player views (merchant / fixture / creator / editor / internal skipped): 13 informational lines in 10 files → `.secondary` (the same move as the earlier own-profile club-post date row; `test_native_ui_accessibility_semantics` already bans `.tertiary` on the semantic views). `CYColor.textTertiary` is not affected: in native mode it resolves to `secondaryLabel` (fallback `#6B6B6B`, 5.3:1). Look unchanged otherwise (no MP section touched).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| search map route preview (step list) | `SearchRoutePreviewView.swift:55` | ✓ | step number `.tertiary` → `.secondary` | Done |
| `subpackagePass` bundle detail (item row terms) | `BundleDetailView.swift:201` | ✓ | terms line → `.secondary` | Done |
| `pages/topic` discovery row meta (预览 / 实验) | `DiscoveryComponents.swift:181-182` | ✓ | status word → `.secondary` (same as the rest of the meta line) | Done |
| club posts feed (repost time, image caption) | `ClubCommunityViews.swift:672, 1557` | ✓ | → `.secondary` | Done |
| `pages/templatedetail` publisher subtitle | `TemplateDetailXbChrome.swift:46` | ✓ | → `.secondary` | Done |
| `subpackagePass` bundle refund quote footer (policy version) | `BundleRefundQuoteView.swift:52` | ✓ | → `.secondary` | Done |
| `subpackageMember` score appeal detail (session line) | `MemberScoreAppealDetailView.swift:24` | ✓ | → `.secondary` | Done |
| `subpackageJourney` report stat tile (未计分 / unknown) | `JourneyReportViews.swift:690, 694` | ✓ | "Not scored" and the unknown value → `.secondary` | Done |
| `pages/playkit` personal profile answers (empty value) | `PlayKitPersonalForms.swift:79` | ✓ | "Not filled in" → `.secondary` | Done |
| club topic detail session rows (address line) | `ClubGovernanceViews.swift:2027` | ✓ | → `.secondary` | Done |
| Not edited | `CastViews.swift` (story flow, on hold), `ChannelAdmissionGovernanceView.swift` (request ids, support-only), `TemplatePlayerPreviewPager.swift` (creator preview), `RewardCouponSelector.swift` (picker placeholder, system placeholder look), dash "—" cells in friend views | — | — | Skipped |

### Run 108 (11-30)
Merged `origin/ui/combined-r7` (mp-states receipt conflicted; took combined's version). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 107 Not done candidate: faded informational text. Scripted scan for `.opacity(0.3–0.6)` on `Text` / foreground styles (one hit, the debug-only `DEBUG ART` label) and for ternary whole-row fades `.opacity(x ? 1 : 0.4–0.65)`. Whole-row fades multiply `.secondary` text (about 4.6:1) down to about 2:1. Kept: disabled controls (exempt), decorative avatars / art (Journey seat circle already dims only the art, JSEAT-11), used letter keys (disabled).

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/signup` 票夹 card (cancelled / expired / locked) | `TicketWalletView.swift` (card body) | ✓ | whole card `.opacity(0.6)` → only the cover art + perforation fade and go grey; title, date, place and notices keep full contrast; VoiceOver value unchanged (status) | Done |
| club co-op topic pool (taken item) | `MPGap/Club/ClubGapManageExtensions.swift:140` | ✓ | row `.opacity(0.65)` removed; the state text (secondary) already says taken | Done |
| co-operation list, official invites (not actionable) | `CoopListParitySections.swift:105` | ✓ | row `.opacity(0.6)` removed; the stage line already shows the state in secondary | Done |

### Run 109 (11-30)
Merged `origin/ui/combined-r7` (11 other lanes' receipts conflicted; took combined's version, this lane does not own them). Sweep index is still build 8b103a0d8 (already read; no open a11y-dt finding). Run 108 Not done candidate: light text over art / maps. Scan of `.white.opacity(0.5–0.85)` text on player screens (11 hits): the image entity card (Home feed tags, eyebrow, card summary) sits on an opaque black backing (clean); the stamp flip card number, roam recap share face and blind-taste screen sit on dark scrims or black (clean); `CYArtCoverHeader` subtitle is DesignSystem (K26, not edited); `DEBUG ART` is debug-only. Two real gaps fixed.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageJourney` city orienteering finish (distance / time hero) | `NativeR2/Motion/MotionR2Metrics.swift` (`MotionR2MoodHero`), `MotionR2Hooks.swift` | ✓ (no section change) | white caption + big number sat straight on the yellow/orange or teal mesh (about 1.1–2.6:1); a black 45 % scrim (60 % with Increase Contrast) now sits over the mesh, caption full white (≥ 4.5:1 on every mood). Flame gauge VoiceOver value "3/5" ("3 slash 5") → `a11y.value.ofTotal` ("3 of 5"). Level A (mood colours kept) | Done |
| roam city board map pins (unlit place) | `CityKit/CityMapLayer.swift` (`CityPin` `.fogged`) | ✓ | the hollow white ring + white 70 % "?" vanished on the light muted map outside fog mode (< 1.5:1); now a dark disc like the claimable pin, ring 75 %, "?" 90 % (≥ 3:1 graphic contrast on light and dark maps) | Done |

### Run 110 (11-30)
Merged `origin/ui/combined-r7` (11 other lanes' receipts conflicted; took combined's version). Sweep index still build 8b103a0d8 (read; no open a11y-dt finding). Run 109 Not done candidate: text on `.ultraThinMaterial` / `.thinMaterial` over photos, and white text over remote images without a scrim (26 material hits, 14 white-text-over-image hits). Clean: Roam Fog/Territory chips (system-following glass over the light map, primary text), PlayKit dice / random-deck cards (glass on the plain page), Home search hero card (opaque black), stamp flip card (68 % gradient scrim), blind-taste screen (black), consent merchant initial (orange tile). Three real gaps fixed.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| cover chips on activity / ticket / route covers (duration, distance, stops, status) | `E1CommerceComponents.swift` (`E1GlassChip`) | ✓ (no section change) | white caption on dark ultra-thin glass fell near 2:1 on bright covers; now dark `.thickMaterial` (near-opaque system glass, no hand-tinted black) keeps it ≥ 4.5:1 on any cover | Done |
| `pages/club` video message card (duration badge) | `ClubComponents.swift` (`E3VideoCard`) | ✓ | same: duration text on ultra-thin glass over the cover art now sits on dark `.thickMaterial` | Done |
| PlayKit camera AR overlay (reply text, image-unavailable, Close) | `PlayKitCameraPresentation.swift` | ✓ | text sat on ultra-thin glass over the live camera feed (contrast depends on the scene); now `.regularMaterial`, Apple's legibility material for text over live content | Done |

### Run 111 (11-30)
Merged `origin/ui/combined-r7` (2 other lanes' receipts conflicted and 9 still carried old conflict markers on this branch; took combined's version of all of them, this lane does not own them). Sweep index still build 8b103a0d8 (read; no open a11y-dt finding). Run 110 Not done candidate: icon-only overlays on photo / cover art (`xmark` / `heart` / `play` under 3:1) and `.secondary` text over `CYIMCoverArt` / `E1CoverArt`. Cover-art text scan clean (activity hero chips use the cover foreground, ticket title sits on a 72 % scrim and moves below the art at AX sizes, inbox avatars are hidden art; social guide / creator rows put `.secondary` text beside the art, not on it). The template beat image remove button is creator-side (palette white on 60 % black, clean). Re-check scans on code added since 11-29 (other lanes): `.onTapGesture` without trait / action (18 hits, all labelled + action or decorative), Reduce Motion on `TimelineView` / `phaseAnimator` / repeat loops (fog layer is gated by its caller), system `.orange` / `.green` text, `.font(.system(size:))` (0), Chinese / English literal accessibility keys (all have en + zh catalog entries): clean. Fixed:

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/club` video message card (play disc) | `ClubComponents.swift` (`E3VideoCard`) | ✓ (no section change) | white play glyph on dark ultra-thin glass over bright generated covers fell under 3:1 (non-text) → dark `.thickMaterial`, same as the duration badge (run 110) | Done |
| `subpackageMember` account deletion (execute-after time, pending) | `DeregistrationParityViews.swift:75` | ✓ | VoiceOver value read "dash" → "Unknown" / 未知 (`PageTemplateVoiceOver.spoken(optional: nil)`) | Done |
| channel progress, own history (best result, none yet) | `NativeChannelProgressOwnHistoryView.swift:21` | ✓ | label read "dash" → "Unknown" / 未知 | Done |
| `pages/member` passport (stamp count, badge count while unread) | `PassportView.swift:314, 432` | ✓ (mp-mine owns order) | stamp count label and badge rail value read "dash" before the read lands → "Unknown" / 未知 (visible "—" unchanged) | Done |
| `pages/roam` passport tiles (history / stamp caption, count unread) | `RoamHomeTabsView.swift:650` | ✓ (mp-roam owns order) | the "—" caption inside the tile link read "dash" → "Unknown" | Done |
| `pages/roam` finish report date line (unarchived record) | `RoamFinishReportView.swift:186` | ✓ | missing date "—" in the combined date · place line read "dash" → "Unknown" | Done |
| `pages/activity` registration sheet venue (no venue) | `RegistrationSheetView.swift:454` | ✓ (mp-activity owns order) | venue "—" reads "dash"; the line is pinned verbatim by `test_activity_registration_parity_w2_06` (`test_activity_banner_and_meeting_point_rows`), so reverted and handed to mp-activity (For other lanes) | Not done (pinned) |
| Visible "—" without a spoken form, rest of the player list (topic duration, coop finance amounts, activity meeting point, journey completed count, live topic distance, club enroll team status, friend group count + friend progress, channel report status, co-op invite terms, roam session distance + shops) | `TopicXcxSections.swift:186`, `CoopFinanceSummarySection.swift:37`, `ActivityDetailView.swift:947`, `PlayerJourneyViews.swift:708`, `RoamLiveTopicSheet.swift:139`, `ClubEnrollmentView.swift:467`, `NativeFriendMetadataView.swift:131`, `NativeFriendProgressCardView.swift:100`, `NativeChannelReportSheet.swift:89`, `CooperationInviteActionSections.swift:196`, `RoamSubpageParityViews.swift:325, 329` | ✓ (owning lanes keep order) | each "—" now speaks "Unknown" / 未知 (`PageTemplateVoiceOver.spoken(optional: nil)` as its accessibility label); visible text unchanged | Done |
| channel appeal evidence (unsupported item) | `NativeChannelAppealEntry.swift:180` | ✓ | the "—" above "Unsupported evidence" is hidden from VoiceOver (the line under it already says it) | Done |

### Run 112 (2026-11-30)
Rebased onto `origin/design/r3-a11y`, merged `origin/ui/combined-r7` (`ActivityDetailView` meeting point: combined now shows a localized "unconfirmed" string, which supersedes run 111's spoken "—", took combined; 11 other lanes' receipts: took combined). Sweep index still build 8b103a0d8 (read; no open a11y-dt finding). Run 111 Not done list: the rest of the visible `Text(verbatim: "—")` scan. Each visible "—" is unchanged (MP copy); VoiceOver now hears "Unknown" / 未知 instead of "dash".

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| group buy / coupon usability (kind, reason unknown) | `WP07CommerceViews.swift:70, 188, 197` | ✓ | unknown group kind and coupon reason read "dash" → "Unknown" | Done |
| channel unread totals (no read yet) | `NativeChannelForegroundUnreadEntry.swift:22` | ✓ | total value read "dash" → "Unknown" | Done |
| channel audit list + detail (no actor, no changes) | `NativeChannelAuditEntry.swift:116, 136, 146` | ✓ | "dash" → "Unknown" (list row is a combined element, now reads "…, Unknown, date") | Done |
| city orientation event detail (meeting point unconfirmed, registered count, ticket price unread) | `CityOrientationEventDetailList.swift:84, 110, 201` | ✓ | three "—" values read "dash" → "Unknown" | Done |
| club operations review sheet (blank profile fields, club type, directions) | `ClubOperationsReviewView.swift:91, 111, 119` | ✓ | blank draft values read "dash" → "Unknown"; typed text unchanged | Done |

Colour-only status dot scan (small `Circle().fill` on player screens, 16 hits): clean. Inbox unread dot (count on the preview line), roam lead bar (ended / leader text beside it), NPC typing dots (bubble labelled "busy"), roam status dot (`CYRoamStatusTag` carries text), timed-challenge round dots and Questo suspect pager (decorative, hidden; state spoken elsewhere), map legend (text label). No change.

## Run 113 (2026-11-30, hourly)

Merged `origin/ui/combined-r7` (11 other lanes' receipts conflicted; took combined's version, this lane does not own them). Sweep index still build 8b103a0d8 (read; no open a11y-dt finding). Run 112 Not done candidate (swipe actions without a VoiceOver action): clean. SwiftUI `.swipeActions` (20 player files) are exposed to VoiceOver as row actions by the system; the two player files with a raw `DragGesture` and no accessibility action (`ObjectCardPileView`, `ConfigR4Kit` reorder) were cleared in run 94 (Gather / per-card buttons; creator-side reorder with a ⋯ menu). Then took the two handoffs to this lane found in other receipts.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| club channel roster (swipe 拉黑 / 举报; ds-consistency handoff) | `ClubChannelMessagingView.swift:1257, 1273` | ✓ (mp-club owns order) | white swipe labels on `.orange` (~2.2:1) and `.yellow` (~1.5:1) → Block on system dark grey (~7:1), Report on `.indigo` (~6:1 light / ~5:1 dark). Same actions, order and labels | Done |
| `pages/roam/index` AX5 sweep fixture (mp-roam handoff, continue 46) | `DesignFixtures/E5bFixtures.swift` (`A11yRoamAX5Fixture`) | ✓ | `a11y-roam-ax5` drew a hand-built mock of the legacy browser; it now mounts `RoamMapHomeFixture()` (the shipping 漫游 tab root, same synthetic readers as `d2-roam`) at `.accessibility5`, so the sweep checks the real map home at AX5 | Done (re-read on the next sweep) |

Other scans this run, clean: transient toasts (every `cyToast` / `clubIslandStatus` goes through the Island path, on by default, which posts an `AccessibilityNotification.Announcement`; `CYResultToast` announces too); avatar overlay state dots (the inbox unread dot is hidden and the count is spoken on the preview line); `.font(.system(size:))` in player files (0); personal-data text fields (name / phone / SMS code all carry `textContentType`). Swipe tints elsewhere: `ClubManagementView:125` approve on `.green` (system convention, as in Phone / Mail) and `NativeChannelRoleEntry:73` on `.gray` (~3.3:1, above 3:1 for the glyph): left as is.

## Run 114 (2026-11-30)
Rebased onto `origin/design/r3-a11y`. Sweep index still build 8b103a0d8 (read; no open a11y-dt finding, `a11y-roam-ax5` re-read waits for the next sweep). Run 113 Not done candidate: the live-roam reveal toast.

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `pages/roam/index` live session, fog reveal toast | `RoamLiveSessionView.swift` (`announceReveal`) | ✓ (no section touched) | `CYRevealToast` is a 2.6 s visual overlay outside the Island, so VoiceOver never heard it. Now posts an `AccessibilityNotification.Announcement` with the existing `roam.fog.toast.a11y` / `a11yUnknown` line, only when the explored percent changes (not on every new tile while walking). Look unchanged | Done |
| `pages/roam/index` POI detail (小红书 copy / 复制原文链接) | `RoamNearbyParityExtras.swift` (`RoamPlaceExtrasSection`) | ✓ (no section touched) | the "copied" line appears at the end of the section, often off screen, and was never spoken. Now announced when it appears. Look unchanged | Done |

## Run 115 (2026-11-30, hourly)
Merged `origin/ui/combined-r7` (clean). Sweep index still build 8b103a0d8 (read; no open a11y-dt finding, the `a11y-roam-ax5` / `a11y-badges-ax5` re-reads wait for the next sweep). Not done candidate: page / hero titles drawn as plain `Text` (`.title` / `.title2` / `.headline`) outside a `Section` header with no `.isHeader` trait, so the VoiceOver rotor's Headings list skips them. Scripted over player views (merchant / fixture / creator / editor / ops / skeleton skipped): 14 `.title`/`.title2` hits and 55 `.headline` hits in Home / Club / Member / Roam / Activity / Play / Topic / Pass / Wallet files. Most are row or card titles inside a combined element (correct without the trait), numbers / codes, or toolbar principal titles. `HomeIndexShelfHeaderView` (no `.isHeader`) has no caller, so not edited. Two real gaps fixed:

| MP page | Native view file | MP sections | Change | Status |
|---|---|---|---|---|
| `subpackageMember` template detail (我的模板 → 详情) | `MemberTemplateDetailView.swift:97` | ✓ (no section touched) | the `.title2` bold page title had no heading trait → `.isHeader`, so rotor Headings jumps to it. Look unchanged | Done |
| `pages/topic/index` hero, no-cover branch (`cover-brief`) | `TopicDetailView.swift:331` | ✓ (no section touched) | the cover branch already marks the topic name `.isHeader`; the no-cover branch did not, so the heading depended on whether the topic has a photo. Same trait now in both. Look unchanged | Done |

## Not done (next run starts here)
- Run 115 finished the hero-title `.isHeader` scan (2 fixed). Next: pages in the area without a row; candidate: verify on device that a heading trait inside a `.combine` hero block (Topic cover + no-cover branches) still lists in rotor Headings.
- Run 114 announced the live-roam reveal toast. Next: re-read `a11y-roam-ax5` on the next sweep build; then pages in the area without a row; candidate: other timed visual overlays outside the Island (`.overlay` + `Task.sleep` auto-hide) that post no announcement.
- Run 113 cleared the swipe-action scan and the two handoffs (club roster swipe tints, `a11y-roam-ax5` now mounts the real map home). Next: re-read `a11y-roam-ax5` on the next sweep build (check the peek row, floating buttons and title at AX5); then pages in the area without a row; candidate: `CYRevealToast` on the live roam map (`RoamLiveSessionView:677`) posts no announcement and is not routed through the Island, so VoiceOver users never hear the "n% revealed" line.
- Run 112 finished the visible "—" scan (11 fixed in 5 files; `NativeWebhookManagementView` is creator-side and `NR2StageResultSheet` is story, on hold: skipped). Run 112 also finished the colour-only status dot scan (clean). Next: pages in the area without a row; candidate (`.labelsHidden()` controls checked in run 112: all 34 keep a non-empty label, clean): swipe actions without a VoiceOver custom action.
- Run 111 finished the icon-on-cover scan (1 fixed) and the literal "—" accessibility label / value scan (2 fixed), and started the visible `Text(verbatim: "—")` without a spoken label scan (41 hits; hero pages fixed: passport, roam tiles, roam finish; registration venue is test-pinned, handed off). Left in that scan: `WP07CommerceViews:70/188/197`, `NativeChannelForegroundUnreadEntry:22`, `NativeChannelAuditEntry:116/136/146`, `CityOrientationEventDetailList:201`, `ClubOperationsReviewView:91/111`, `NativeWebhookManagementView:106` (creator), `NR2StageResultSheet:66/71` (story, on hold) (check each parent for an existing spoken value first). Then `Image` overlays on `AsyncImage` avatars (presence dots / badges) that carry state only by colour.
- Run 110 finished the glass-over-photo / white-text-over-image scan (3 fixed). Next: pages in the area without a row; candidate: `Image` + `Text` overlays on `CYIMCoverArt` / `E1CoverArt` (bright generated art) with `.secondary` text, and icon-only buttons on photo overlays (`xmark` / `heart`) under 3:1 graphic contrast.
- Run 109 finished the light-text-over-art scan (2 fixed). Next: pages in the area without a row; candidate: text on `.ultraThinMaterial` / `.thinMaterial` capsules over photos (hero badges, image overlays) and `.foregroundStyle(.white)` text over `AsyncImage` without a scrim.
- Run 108 finished the faded-text scan (3 whole-row fades removed). Next: pages in the area without a row; candidate: text on `.ultraThinMaterial` / `.thinMaterial` over photos or maps (contrast not guaranteed), and `.foregroundStyle(.white.opacity(0.7–0.85))` on dark art.
- Run 107 finished the `.tertiary` text contrast scan (13 lines, 10 files). Next: pages in the area without a row; candidate: `.opacity(0.4–0.6)` applied to informational `Text` (faded labels below 4.5:1).
- Run 106 closed the month/day spoken dates (official service window). Next: pages in the area without a row.
- Run 105 finished the month/day spoken dates (ticket tag, roam route name, IM row time, chat divider). Left: `OfficialPrivateFactsText.window` (Text concatenation "12/5 2:00 PM (Beijing time)" — needs a parallel spoken builder), `MiniCropView` nav title "Crop 2/3" (navigationTitle has no separate spoken label). Then pages in the area without a row.
- Run 104 finished the player "n/N" counter list (9 fixed). Left, lower priority: month/day "%lld/%lld" dates read as dates (`IMInboxViews`, `TicketWalletView:485`, `RoamSubpageParityViews:208`, `OfficialPrivateFactsText`, `TopicPurchaseRevealMount`); `MiniCropView` nav title "Crop 2/3" (navigationTitle has no separate spoken label). Then pages in the area without a row.
- Run 103 did the `LabeledContent` scan (clean) and 9 files of the "n/N" catalog-string scan. Left from that scan (player, no spoken form yet): `NearbyTeamViews:442` leader line, `MiniCropView:127/245` crop progress, `TicketPassSheet:117` pager position, `PlayLeadBar:66` arrived, `TeamOrientBoardView:84` summary, `NativeChannelChainView:94` chain slots, `ClubHostCertImagesSection:62` / `ClubGapRound4Views:96` cert photo count, `PlayDirectorBroadcastForm:120` length, `BundleAppealView:67` evidence; month/day "%lld/%lld" dates (`IMInboxViews`, `TicketWalletView:485`, `RoamSubpageParityViews:208`, `OfficialPrivateFactsText`, `TopicPurchaseRevealMount`) read as dates, lower priority.
- Run 102 finished the leading-glyph-in-text-button scan (4 fixed). Next: pages in the area without a row; candidate: `Section` rows of `LabeledContent` pairs inside a `VStack` (label and value read twice), (the `Toggle` leading-glyph scan is clean: the one hit is a `Label` icon in merchant).
- Run 101 finished the non-ternary glyph-in-`.combine` scan (3 fixed). Next: pages in the area without a row; the trailing-chevron-in-button scan is done too (9 fixed). Candidate: `Section` rows of `LabeledContent` pairs inside a `VStack` (label and value read twice), and leading decorative SF Symbols inside text `Button` labels that are not `Label`s (read before the title).
- Run 100 finished the `Text` + `Image` status-row scan (1 fixed). Next: pages in the area without a row; candidate: `Section` rows of `LabeledContent` pairs inside a `VStack` (label and value read twice), and `Image(systemName:)` (non-ternary) inside `.combine` rows that are not `Label`s.
- Run 99 finished the multi-`Text` `ForEach` row scan (10 combined). Left on purpose: `FreeExploreBundleGapSections` / `ClubGapReferenceSettlementView` rows hold buttons (combining would hide them); `TopicTeamsCard` rows sit in one tappable card. Next: pages in the area without a row; candidate: `Section` rows of `LabeledContent` pairs in a `VStack` (label and value read twice) and `Text` + `Image` status rows with no `.combine`.
- Run 98 finished the like / favourite toggle scan (clean on live screens) and combined the explore-completion rows. Next: pages in the area without a row; candidate: other `ForEach` list rows built as a bare `VStack` of 2+ `Text`s inside `Section` without `.combine` (several VoiceOver stops per row).
- Run 97 finished the per-row `ShareLink` scan (3 fixed). Next: pages in the area without a row; candidate: per-row like / favourite toggle buttons (`heart` / `bookmark`) in feed cards missing `.isSelected` or a named value.
- Run 96 finished the `DisclosureGroup` label scan (3 fixed) and the `Link` label scan (17 player hits: stop addresses carry an open-in-Maps hint, article links read their title, phone links read the number; clean). Next: pages in the area without a row; candidate: `ShareLink` buttons with a generic "Share" label repeated per row.
- Run 95 finished the `.contain` + label / trait / action scan (2 fixed, the rest clean). Next: pages in the area without a row; the `GroupBox` heading scan is clean too (6 player `GroupBox(label)` uses get the heading from the system; the one hand-built heading, team pool, already has `.isHeader`). Candidate: `DisclosureGroup` labels with extra text that speak twice.
- Run 94 finished the swipe-action icon scan (clean), the tap-gesture trait scan (medal deck fixed) and the drag-only control scan (9 files without an accessibility action: both scratch cards have a Reveal directly button, the roam stamp note has Send and its tear / scratch switch to plain controls under VoiceOver, object pile has Gather + per-card buttons, mini bar has Collapse, ticket tilt / press wave / pile scatter are decorative, `EditorDragReorderStack` is creator-side with ⋯ menu + rotor; clean). `.contain` + label / trait / action scan started: play verdict fixed. Next: finish that scan (`SearchMapOfflineBanner`, `SessionOfflineRetrySupport`, `RequestReferenceRow`, `CityPropertySheet`, `TeamPoolHintSection`, `E1TicketCard`, `PersonalLocationShareView` hits: check whether the value / hint sits on the container or on a child), then pages in the area without a row.
- Run 93 finished the per-row ⋯ label scan (3 fixed) and the per-row trash / pencil / remove icon scan (38 hits; 2 files fixed; creator / condition editors' remove buttons sit beside their own text field, read next; game import delete is a menu item). Per-row verb button scan (follow / remove / approve, 40 hits): team member 移出 fixed; creator editor remove buttons sit inside their own form row (read in context); club follow buttons are one per detail page. Next: pages in the area without a row; candidate: `swipeActions` rows whose only label is an icon (`Button { } label: { Image(...) }` inside `.swipeActions` with no text).
- Run 92 finished the bare-value `Menu` label scan (2 fixed). Next: pages in the area without a row; candidate: toolbar icon-only `Button`s whose `Label` title is a generic verb ("More", "Edit") that repeats on the same screen without context.
- Run 91 finished the `Slider` / `Stepper` unit scan (7 fixed). Next: pages in the area without a row; the hidden-label picker / empty-title field scan is clean too. Candidate: `Menu` labels that are a bare value ("3" / "¥12") with no noun for VoiceOver.
- Run 90 finished the fixed side-column scan and the Reduce Motion loop scan (both clean). Next: pages in the area without a row; candidate: `.transition(.move(...))` / `.offset` slide-ins on hero screens that ignore Reduce Motion (should cross-fade), (slide-in scan clean: every file with a move / push / asymmetric transition reads Reduce Motion); 1 s countdown scan done (3 fixed). `ProgressView(value:)` scan re-checked (32 player bars: every one is labelled with a spoken value or hidden beside a spoken count; clean). Next candidate: `Slider` / `Stepper` in play kits whose value reads as a raw number without a unit.
- Run 89 finished the map overlay capsule scan (2 chips + 1 toast capped). Next: pages in the area without a row; candidate: `CYFogCoverageBadge` VoiceOver drops the "n unconfirmed" part (label + percent only) and reads "—" as dash (DesignSystem, see For other lanes); the fixed-height detent scan is done too (1 scaled); candidate: `.frame(width: N)` side columns beside text in sheets at AX5.
- Run 88 finished the top-inset header scan (2 stacked). Next: pages in the area without a row; candidate: `.overlay(alignment: .top)` / `.overlay(alignment: .bottom)` capsules on map screens holding text with `lineLimit(1)` at AX sizes.
- Run 87 finished the `.principal` title scan (2 capped). Next: pages in the area without a row; candidate: `.safeAreaInset(edge: .top)` headers that hold text (they push content down at AX5; check they scroll or cap).
- Run 86 finished the `Spacer` + bordered button row scan (2 stacked). Next: pages in the area without a row; the `Menu` / `Picker` beside a title scan is clean too; candidate: `.toolbar` `.principal` custom title views without `cyWrapText`.
- Run 85 finished `TopicDetailView` sections (2 stacked), club tabs (clean) and the fixed chip-row scan (3 wrapped) and the trailing-value column scan (2 stacked) and the small-button-beside-text scan (2 fixed). Next: pages in the area without a row; candidate: `HStack` rows with a `.controlSize(.regular)` / `.borderedProminent` button and a `Spacer` beside a title (`Spacer()` + `Button` within 4 lines, not in a toolbar).
- Run 84 finished the glyph-only selection list scan (3 fixed), the expand / collapse value scan (clean) and the `Toggle`-inside-`HStack` scan (no player hits; toggles sit in `Form` / `List` rows, which wrap at AX sizes). Next: pages in the area without a row; candidate: `TextField` with only a placeholder and no label inside `Form` (VoiceOver drops the placeholder once text is typed).
- Run 84b finished the custom tab / segment `.isSelected` scan (clean) and stacked the d20 tier capsules at AX sizes. Next: pages in the area without a row (`TopicDetailView` sections, `ClubDetailView` tabs at AX5); other fixed chip rows (`ForEach` inside a plain `HStack` with 3+ text capsules) beyond the `allCases` ones checked here.
- Run 83 finished the hidden-label control scan (clean) and the glyph-only state scan (3 fixed + 2 contrast). Next: pages in the area without a row; candidates are custom tab bars outside `CYTabs` missing `.isSelected`. (Square card like / comment counters in `SquareComponents` / `SquareXcxPostCard` checked: read-only labels that speak "n likes" / "n comments"; clean.)
- Run 82 finished the bottom action bar scan (self-play pay row fixed; journey report done by the twin run) and the `maxHeight` cap scan (clean). `.bottomBar` toolbar items checked (system-managed). Bottom overlay scan done (27 hits, 1 fixed). Top overlay scan done (clean). Next: pages in the area without a row (e.g. `TopicDetailView` sections, `ClubDetailView` tabs at AX5), then `Toggle` rows with long labels inside `HStack`.
- Run 81 finished the equal-width helper-row scan (3 fixed), the fixed peek-detent scan (4 fixed), the bottom action bar scan (1 fixed) and the `.frame(maxHeight: N)` scan (19 player hits, all images / art / key frames; clean). Next: pages in the area without a row; candidates are toolbar `Menu`s whose only state is an icon change (accessibility value, like the run 77 friend filter), and `Toggle`-like custom buttons missing `.isSelected` / `.isToggle`.
- Run 80 finished the multi-column grid scan (4 fixed) and the `stat(...)` helper rows (5 stacked at AX sizes). Next: other equal-width `HStack` rows whose cells are not named `stat` (`metric`, `tile`, `pill` helpers with `frame(maxWidth: .infinity)`) in files with no AX switch, then pages in the area without a row. `NativeGalleryScreens` (gallery, internal) skipped.
- Run 79 did the play-kit fixed tile scan (both bingo grids go to one column at AX sizes) and the initial avatar scan (clean). Next: other multi-column `LazyVGrid`/`Grid` with `.flexible()` columns and text cells at AX sizes (count 2 grids, `GridItem(.adaptive(minimum:))` with small minimums), then pages in the area without a row.
- Run 78 did the fixed-frame text scan (hangman tile fixed; everything else is images). Next: pages in the area without a row; candidates are other play-kit tiles with fixed sizes (`PlayKitQuestionForms`, `PlayKitDecisionProgressViews`) at AX sizes, and `@ScaledMetric`-less avatar initials.
- Run 77 closed the run 76 list (chat title, channel title + date heading, friend filter value). Next: `Text` inside `.frame(height: N)` containers (multi-line, not on the same line). Scan of other player `.principal` titles using `cyWrapText`: none left.
- Run 76 did chat history, message detail, appeal detail (dash reads). Next: `ClubChannelMessagingView` (no dash/slash hits; check AX layout and icon buttons), `Text` inside `.frame(height: N)` containers, friend directory filter accessibility value. Chat history principal title at AX sizes shows only the avatar; check it still speaks the conversation name.
- Run 75 finished the run 74 page list (Messaging home, club calendar, friend directory, stamp camera). Next: `Text` inside `.frame(height: N)` containers (multi-line, not on the same line), then remaining area pages without a row (`MessagingHistoryView`, `MessagingMessageDetailView`, `ClubChannelMessagingView`). The friend directory filter menu icon only changes fill when a filter is on; consider an accessibility value ("Filter on") with a new catalog key.
- Run 74 did the long-press / swipe / context-menu scan (clean) and the `minimumScaleFactor` scan (2 fixed). Fixed-width label column scan (`Text` + `.frame(width: N)`): only internal `*SectionView` audit screens hit (SevenDayLaunch, PublishTopicModeration, GrowthAndLeaderboardParity), out of scope. Next idea: `Text` inside `.frame(height: N)` containers (multi-line, not on the same line), then pages in the area without a row (`MessagingHomeView`, `ClubEventCalendarView`, `NativeFriendDirectoryView`, `RoamStampCameraView`).
- Re-read `a11y-badges-ax5` (run 60b: glyph drops at AX sizes so "Unlocked" no longer hyphenates) on the first sweep that contains run 60b.
- Next pages in the area without a row (Roam map panel is coordinator-settled, do not edit `CYMapChrome` / `RoamBrowserView`; shared `App/DesignSystem` Dynamic Type is Cursor K26): Read `cursor-k60-a*.md` `lane-layout` rows once they exist. Deferred-merchant: `CouponManagementView`, `ClubOpsCustomerViews`. Runs 61–62 finished the run 59/61 scan list (run 62: `ProjectEditRichStoryForms`, `ClubOpsGovernanceSections`; `UnifiedTicketExecutionMatrixSectionView` internal). Run 62 also did `WorkshopCommerceView`, `PlayKitScreen` header, `CityMonopolyTerritorySection` result. Run 63 did `OfficialPrivateViews`, `CityAcquisitionView`, `PlayRecoveryViews`, `ClubManagedProjectsSection`, `VideoBountyView`, `PlayAdvancedView`, `E1ActivityDetailParts`, `ClubCheckinRailView`. Run 63 also did `MapPublicStoryNodeDetailView`, `CityFairnessView`, `RegistrationAlipayPayRows`, `NativeChannelCheckinView`, `CityBoardScreens` ledger. The run 62 dash/slash list is finished; run 65 did the `Text(verbatim: x ?? "—")` scan (18 files; PublishingModes reverted). Run 71 closed `BundleExitSwapView.swift:94` (already spoken as Unknown). Left: scan `?? "—"` passed through helpers (`CYFactRow` value args are K26); `CityMonopolyTerritorySection` lines 269/393/412 still show "—" fallbacks in `CYFactRow` (shared row, K26).
- Run 68 did the `LabeledContent` "—" callers (PlayKitTimedChallenge, PlayExperience leaderboard, ProfileEdit, ClubOperationsReview). Left: `CYFactRow` callers with "—" (`CityFairnessView:207`, `CityActionBudgetView:87-88`, `RoamTerritoryView:234/291`, `CityNeutralTaskResultRecoveryView:70`, `CityMonopolyTerritorySection:269/403/422`) need a `spokenValue` on `CYFactRow` (K26 / ds-consistency, see For other lanes). Next: pages in the area without a row.
- Run 69 did nested controls in combined rows (5 fixed). Next: pages in the area without a row; the `.ignore` scan is done too (3 fixed).
- `OrientScoreView` `.unknown` state shows "—" as the empty-state detail (`CYEmptyState detailVerbatim:`); VoiceOver reads "dash". Needs a spoken-label option in `CYStates` (K26 owns `App/DesignSystem`) — noted, not edited.


## For other lanes
- mp-roam: `RoamBrowserView.swift:706` list row shows a trailing `chevron.right` inside an `.accessibilityElement(children: .combine)` row without `.accessibilityHidden(true)`, so VoiceOver appends the symbol name. a11y-dt does not edit this coordinator-settled file; add `.accessibilityHidden(true)` to the chevron.
- ds-consistency: `CYFogCoverageBadge` (`App/DesignSystem/CYFogEngine.swift:31`) sets `.accessibilityValue(percentText)` only, so VoiceOver never hears the "n unconfirmed" cells shown beside the percent, and an unknown reading is spoken "dash". Add the pending count to the value and map "—" to an Unknown string.
- en-layout: `ClubChannelMessagingView.swift` new-message jump pill reads "1 new messages" in en (inline `copy(...)`, no plural); use a plural catalog key.
- mp-club: `tools/check_club_event_calendar.py` fails on combined-r7 at its first check ("normal club-detail entry": `ClubDetailView.swift` no longer contains `ClubEventCalendarView(clubID: id, identity: reader.clubIdentity, governance: governance)` verbatim). Pre-existing, not caused by a11y-dt; update the entry or the check.
- ds-consistency: `CYFactRow` (`App/DesignSystem/CYCityKit.swift:38`) combines label + `Text(verbatim: value)`, so a "—" value is read "dash" on 9 city/roam rows. Add `var spokenValue: Text? = nil` used as the value text's accessibility label (or map "—" to `PageTemplateVoiceOver.spoken`).
- mp-publish: `PublishingModesViews.swift:131` (unconfirmed place) and `:664` (fact row value) show `Text(verbatim: x ?? "—")`, read "dash" by VoiceOver; add `.accessibilityLabel(PageTemplateVoiceOver.spoken(optional: x))` and re-pin the wizard digests (a11y-dt cannot, the slices are sha-pinned).
- ds-consistency: `CYPlainStat` (`App/DesignSystem/CYInPlaceResult.swift`) has no spoken-value field, so the city board strip reads "3 slash 5" and "dash". Add `var spokenValue: Text? = nil` and use it as the cell's accessibility value; callers then pass "3 of 5" (`a11y.value.ofTotal`) / "Unknown".
- en-layout / mp-roam: `MapPublicStoryNodeDetailView.swift:~121` shows a debug-like English line "node #id · topic #id · chapter #id" to players, and `templateBlock` formats duration as "\(duration) min" by hand (English in zh-Hans).
- i18n-r3: `mp.vb.views` (video bounty accruals) prints "— / —" for missing view counts; give the catalog string a spoken-friendly form.
- coordinator: run 63 accidentally rebased this branch over the combined-r7 merge (combined-r7 commits re-applied linearly, identical tree); a follow-up merge of 180f01696 restores ancestry, so merging the branch stays clean.
- en-layout: `RoamTerritoryView.swift` nearby/mine cards format "\(Int(dist))m" and "\(n) pts" by hand; use `Measurement`/`.formatted` and a localized points string.
- **mp-home / mp-mine** (sweep 17:24, `a11y-passport-ax5`): the screen is still dimmed under the grey launch
  overlay with the logo watermark at capture time (same symptom as the 16:53 `d2-home` note) — it must never dim a
  tab root. Also the `a11y-passport-ax5` fixture opens the badge wall, not the passport.
- Release-exclusion audit (`tools/check_design_fixture_release_exclusion.py`) fails on combined-r7 independent of this lane:
  `CityDiceFixture`, `CityKitFixture*`, `D2MeFixture`, `E3PressStyle`, `FixR3PlayRoamBFixtures`, `R3InPlaceKitFixture`, `R4*` are
  declared under `App/DesignFixtures` but missing from `DesignFixtureReleaseExclusionAudit.symbols` (ds-consistency / owning lanes).
- i18n-r3: `ClubComponents.swift:357` video play glyph `.accessibilityLabel(Text(verbatim: "Play"))` is English-only.
- i18n-r3: `MPGap/Club/ClubGapRound4Views.swift` accessibility label `"删除凭证图片 \(index + 1)"` is a Chinese literal key (no en).
- mp-roam: `cyMapPanelColor` is now `CYColor.bgElevated` (ds-consistency, kept in run 19); re-check any map panel content you own that assumed a black panel (white text / white strokes).
- mp-mine / en-layout: passport stamp + badge counts read "3 共 12" in zh-Hans (`passport.stamps.ofTotal` = "共 %lld" after the big number); consider "3 / 12" or "已集 3 · 共 12" so the pair reads as one phrase (VoiceOver already says "3，共 12").
- mp-activity: `RegistrationSheetView.swift:454` venue fallback `Text(verbatim: "—")` reads "dash" in VoiceOver; add `.accessibilityLabel(PageTemplateVoiceOver.spoken(optional: nil))` and update the verbatim pin in `test_activity_registration_parity_w2_06.py:140` (a11y-dt does not edit that test).
