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
| g1-play-story (final) | f7d0ab3d6 | PlayHelpLadderPanel.swift: took the lane's two typed sensoryFeedback modifiers over the integrator's interim fix. |

Not merged (STATUS not DONE at last fetch): g1-play-shell, g2-launch, g2-pages-ops, g3-content-render,
g4-known-gaps, g4-wp11 (all PARTIAL); g5-kits (not DONE yet).

CI ledger: 6 retirement reviews added (tests removed by c88f0d399, e27cf126a, 376403dcb, 8c03910b4). `check` → PASS.
