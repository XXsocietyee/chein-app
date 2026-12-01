# G5-integrator ledger

Branch `parity/g1-integration`. Lanes are merged only when their `docs/parity-*/<lane>.md` ends with `STATUS: DONE`
(g3-ci is merged first, by brief). After every batch: `tools/generate_project.py` (when registration changed),
CI ledger refresh as in `docs/parity-g3/ci.md` (`refresh --base 24bc3b297046dda6a6d0d34c3226ac9a69203ebc`,
retirement reviews for removed tests), `current_ci.py check`, `check_scaffold.py`, push.

`Resources/Localizable.xcstrings` conflicts: three-way JSON merge per key (union of keys; when both sides changed a key,
per-language entries merged), written back with indent 2, `ensure_ascii=False`, trailing newline. No key had both
sides changing the same language value in this batch.

| lane | merged SHA | conflicts and resolution |
|---|---|---|
| g1-collect, g1-playkit-b, g1-playkit-c, g1-roam, g1-team-journey, g2-behaviour, g2-pages-player, g2-wp-commerce, g2-wp-money, g2-wp-tail, g4-closeout, g4-wp10 | (already in base `76962f680`) | — |
| g3-ci | d2c2ff2cf | none |
| g1-playkit-a | abeadaecc | **CameraKits.swift** object card: MP `playkit/index.wxml:222` draws `cy-playkit-objectcard` for CARD mode when not inline, and that component shows one still (`_showInfo`: cutout → source → frames[0]) with no spin-card; inline it falls back to `playkit-photocheck`, whose passed card is `cy-spin-card`. Kept playkit-b's still image for the full screen, added playkit-a's turntable / tilt / caption / 拖动转一圈 behind `inline` (`presentation == .inline`); `brokenTitle` kept on both. **NativeGameScreenHost.swift**: childKinds union (+barter, mixer); direct send = playkit-a `sendsDirectly` (accusation: only 确认指认) OR playkit-c `directWriteKinds` when not an accusation, one `nativeWriteDirect`. **NativeGameSensorKit.swift**: audio kits keep playkit-c flow (`attemptAtRun: Int?`, auto start/submit); ballshake / compass keep playkit-a flow (its run attempt renamed `sensorAttemptAtRun`, count-in, autoSent); `issueKey` merged (audio readFailed + ballshake/compass notices). **PlayKitAdditionalSensorMachines.swift**: kept both — `audioMaximumGap` 0.5 s with `>=` for sound, `maximumGap(for:)` (3.5 s acceleration, 0.5 s heading) for the rest. xcstrings: JSON merge. |
| g2-api-player | effb7f451 | **TicketWalletService.swift**: kept integration side (same dedupe plus stop when a page adds no new row — superset). xcstrings: JSON merge. |
| g2-api-ops | e402d26f5 | **MerchantGapRound4.swift**: comment-only conflict; took api-ops comment. |
| g1-play-story | 449439bea | xcstrings: JSON merge. |
| g1-template | 9fea9c7f4 | xcstrings: JSON merge. |
| integration head (lead) | ea53783ef | none (ledger re-refreshed). |
| g1-play-story (follow-up) | e2b70ff9d | xcstrings: JSON merge. Post-merge fix: `PlayHelpLadderPanel.swift:415` untyped haptic (design lint FAIL) — superseded by the lane's own fix. |
| g3-mp-delta | 5c94c19f9 | xcstrings: JSON merge. pbxproj registration auto-merged (generate_project.py: no diff). 1 retirement review added (21cabd60c, nearby merchant distance test). |
| g5-journey | e46859ac3 | none (pbxproj auto-merged; generate_project.py: no diff). |
| g5-kits | be35a25b8 | Branched before playkit-a / play-story landed, so it duplicated two features. **Hint charge** (`PlayHintChallenge` / `PlayHintCharge` in Core/PlayHelpLadder.swift, `NativeGameHintSheet`): kept play-story's types and sheet — MP `play-help-panel.js:210-214` reads only `target ?? targetTaps` (g5's extra `count` / `enabled:false` reading is not in the MP); kept g5's `PlayHelpRow.needsCharge` / `.charge`; removed g5's duplicate structs and `App/NativeR2/Games/NativeGameHintCharge.swift` (project regenerated). **Kit drafts** (`PlayKitDraftStore`): kept the G1 store (`Core/PlayKitDraftStore.swift`, MP key `cy_kit_draft:`, profile step kept) and `model.draftScope`; removed g5's second store, `draftAccountScope` and `draftKey` state; g5's call sites mapped (`flushKitDraft` → `saveKitDraft`, new `dropKitDraft` on 放弃 clears the G1 key and resets `dirty` first so the close flush cannot re-save it). **PlayKitScreen**: cooldown `onChange` + `cooldownSeenAttempts` added beside the G1 draft hooks. **NativeGameScreenHost**: G1 terminal section kept, g5 cooldown notice under the controls. **NativeGameSensorKit**: kept playkit-a/c start button (challenge gate; compass attempt is recorded by playkit-a `autoAdvance`). **PlayAdvancedRuntime**: kept `draftScope`. Tests in `PlayKitG5KitParityTests` (draft store, hint challenge / charge) rewritten to the kept APIs; the `enabled:false` → nil assertion dropped (not MP). xcstrings: JSON merge; 4 en/zh values changed on both sides (`playHelp.charge.orb/prompt/cancel`) kept the play-story text (MP visible 取消, aria 取消充能 stays on the a11y label). |
| g1-play-story (final) | f7d0ab3d6 | PlayHelpLadderPanel.swift: took the lane's two typed sensoryFeedback modifiers over the integrator's interim fix. |

| g6-perf | b64cb15c9 | none. |
| g6-a11y (PARTIAL; merged on lead instruction) | 3276a7474 | **IMInboxViews.swift**: g6-perf `CYAsyncImage` kept inside g6-a11y's `Group { … }.accessibilityHidden(true)`. **PlayerJourneyViews.swift**: integration's B7 date logic kept, plus g6-a11y spoken range label. pbxproj / app-unit shard test plans regenerated. xcstrings: JSON merge. |

| g2-pages-ops | 6f0f301ef | **MerchantOnboardingView.swift**: both new states kept (WP-03 claim sheet + pages-ops owned-club handover). **MerchantGapRound4.swift** `acceptOperatorInvite`: kept `{token, requestId}` — MP `pages/merchant/team/index.js:810-818` sends `requestId`. **test_coop_fixture_lifecycle_diagnostic**: pin recomputed over both changes (pages-ops 帖文 / loadFailed + G6-a11y rows) → 547068d9, both reasons kept. xcstrings: JSON merge. |

| g2-launch (PARTIAL: rest owner/backend; merged on lead instruction) | 9d64aa7b0 | pbxproj / app-unit shard test plans: regenerated with `generate_project.py`. |
| g4-wp11 (PARTIAL: rest device/owner; lead instruction) | 8634f56ba | none in git. Post-merge: its `AppSession.account` willSet line broke the older `test_community_media_integration` string pin; the hold release now sits in its own `if account?.id != newValue?.id { … }` clause right after `platformConsumers.invalidate()` (same trigger and order), and `test_wp11_session_location` was re-pinned to that form with the reason. |
| g4-known-gaps (PARTIAL: rest blocked; lead instruction) | e71a8574f | none. |
| g3-content-render (audit + Core fixes; lead instruction) | 2376e4e64 | none (its Core commit was already on the branch through g5-kits' cherry-pick 707bc7d48). |
| (post-merge fix) | — | `Core/MerchantDeskTodayArrivals.swift` (from g2-pages-ops): `topicIndex!` force unwraps replaced with a non-optional index; fixes `test_k50_r04_release_crashes` (release-reachable crash sites). |

## G6-a11y owner fixes applied by the integrator (lead instruction 12-01)

| item | file | fix | pin / test |
|---|---|---|---|
| 1-3 | App/ObjectBadgeViews.swift | spoken 3D preview label via `appJoinedPair`; 如何点亮/获得条件 as literal `ChannelCopy` pairs; badge name `.isHeader` (g6-a11y c5748d1d7 reverted back in) | `test_object_badge_wall_layout` re-pinned 64b5fecb → 5d47b950 with reason |
| 4-5 | App/PublishingModesViews.swift | place-picker row combined + `.isSelected`, checkmark hidden; collaborator name `lineLimit(isAccessibilitySize ? nil : 1)` (ef2285528 reverted back in) | `test_activity_publishing_wizard` `SUFFIX_SHA` 81fd9549 → b5a3b54c with reason |
| 6 | App/CoopRelationDiscoveryView.swift | unopenable relation card `.accessibilityElement(children: .combine)` | `test_coop_fixture_lifecycle_diagnostic` re-pinned (with item 9) 108904900 → 2ca3af6f |
| 7 | App/CharacterCardReadbackView.swift | unknown state combined before label, value via `PageTemplateVoiceOver.spoken(optional:)`, `.isButton` + refresh action | `docs/issue5-hunks/C02-ios-pbx.rnhunk.md` SHA256 line be69f968 → a22fd49b with a reason line (`test_c02_world_party_character`) |
| 8 | App/OfficialEventDetailView.swift, Core/OfficialEventDetailPresentation.swift | facts strip "N/M": `OfficialDetailFact.count` carries the numbers; value spoken `a11y.value.ofTotal` | — |
| 9 | App/CoopRelationDiscoveryView.swift, App/CoopRelationCardDetails+Port.swift | openable merchant row: hours / venue tags / suitability as the accessibility value (`CoopRelationCardDetails.accessibilitySummary`) | same pin as item 6 |
| 10 | App/ProfileOrdersView.swift, Core/ProfileOrderSourcePresentation.swift | order time range spoken with month-day names (`ProfileOrderTimeRangeText.moments`, `official.w206.window.range.spoken`) | — |
| 11 | App/PlayKitTimedChallengeView.swift | countdown ring animation nil under Reduce Motion | — |
| 12 | App/ClubEnrollmentView.swift, Tests/AppUITests/ClubEnrollmentFlowTests.swift | status chip hidden from accessibility, person button carries the status as its value; UI test now taps `club.enroll.profile.121` (same 核销详情 destination) | UI test retargeted (not run here) |
| 13 | (PublishingModes contract pin row) | covered by items 4-5 | — |

Contract checks: full `Tests/ContractChecks` run before and after these fixes — identical result (42 modules fail on both, all pre-existing; e.g. `test_accessibility_hardening_wave` PlayerGapViews pasteboard). Swift not compiled here.

Not merged at last fetch: g1-play-shell (PARTIAL, play-page lane still running), g6-craft (doc ends `STATUS: PARTIAL`; the lead's rule is to merge it only once it says DONE).

Contract checks on the final head: the full `Tests/ContractChecks` run fails the same 42 modules as before the integrator's fixes (all pre-existing on the base); no new failure.

CI ledger (note: `docs/` is inside the ledger snapshot, so the refresh must come after the last doc edit — two pushes, 7cae3b5e6 and 10f8386fd, failed `controls` for that reason and were followed by a refresh-only commit): refreshed after every batch with `refresh --base 24bc3b297046dda6a6d0d34c3226ac9a69203ebc`; 7 retirement reviews added (tests removed by c88f0d399, e27cf126a, 376403dcb, 8c03910b4, 21cabd60c). `current_ci.py check` → PASS, `check_scaffold.py` → PASS on the final head. Swift is not compiled here; native-ios CI on `parity/g1-integration` is the compile check.

STATUS: PARTIAL - every lane whose doc says DONE, plus the lead-approved PARTIAL lanes (g2-launch, g4-wp11, g4-known-gaps, g3-content-render, g6-a11y), is merged with conflicts resolved from the MP source, and the 13 G6-a11y owner fixes are applied with their pins regenerated. Not merged yet: g1-play-shell and g6-craft, whose docs are not DONE. Ledger and scaffold pass. Swift compile is left to native-ios CI.
