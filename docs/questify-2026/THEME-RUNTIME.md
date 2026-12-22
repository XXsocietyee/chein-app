# Theme creation and play in Chein 1.0

QuestRuntime is the Swift runtime inside Chein’s data-driven theme engine. Players write the story and choose a game. The app selects native components from a bounded vocabulary. Only the service can authorize a run, reveal a branch, award progress or settle a score.

| Entry | Call path | Invariant |
|---|---|---|
| Create a theme | L18 TopicEditorScreen → [L18PublishLive](../../App/CheinDataL18PublishLive.swift) → ProjectEditCoordinator | Keep the selected MapKit coordinates. Re-read personal draft templates under the current account before submission. Apply only an eligible gameplay reference to the selected node. A library read grants no publishing rights. |
| Start from a topic | SessionTopicSelfPlayView → SessionPlayRuntimeView → [PlayExperienceView](../../App/PlayExperienceView.swift) | Derive station text from the current visible server snapshot. A completed station may reveal its pass text while the player retains story access. |
| Start from a ticket | [L19GamesLive](../../App/CheinDataL19GamesLive.swift) → PlayLiveStationPage | Reuse the session coordinator for advanced and device tasks. Recheck visibility on every read, including after a team branch change. |
| External game | PlayNodeDetailView → ExternalGameRunnerSheet | Check the bound game version and original scope. Discard stale results. A free trial cannot complete a scored node. |

## Bundled, free episode

[零点以前的回声](RADIO.md) opens from the live home menu. It ships a signed local episode with the app. Each device saves its own bookmark. A nearby pair can restore one recording together. This path has no ticket, remote release, server score or payment authority.

## Online and packaged content

Both play entries use [QuestRuntime.liveStation](../../Core/QuestRuntime.swift). The existing online content manifest identifies service content. It cannot stand in for a signed package.

For a package, [verify the original manifest and assets](../../Core/QuestPackage.swift) against separately trusted keys, then match the authorized package ID, version and preview grant. The [v1 theme](../release/quest-theme.schema.json) binds chapters, station IDs, style, tasks and triggers. A step requires a matching server snapshot. A trigger can suggest an attempt only. Live package issuance, key distribution and entitlement checks still need end-to-end verification.

## Before release

Run QuestPackageTests, QuestStationTriggerTests, OwnedTemplateConfigurationTests, TicketWalletPlayEntryTests and the L18PublishTests and L19GamesTests package suites. Keep the TEST-only team channel routes closed in Release. Verify an authorized creation, publication, two-player run, account change, interrupted submission and mid-run content update on TEST. Measure sustained map, media, game and messaging load on phones.
