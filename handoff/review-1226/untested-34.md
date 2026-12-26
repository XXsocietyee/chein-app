# Build 34: new code no test covers (review 1226)

Material: `git diff origin/ui/batch-1222-b32...origin/ui/batch-1222-b34-app` (a28438c00, 1347 commits, 790 source files outside dice) and PR heads 1592 (8bcc3aebd), 1593 (04bbab401), 1596 (c3581095f), 1601 (3f507c82d). Read with git only. Dice files ignored.

Status: in progress. Areas get filled in order: orders/payment/refunds, joining/leaving/tickets, play session/offline, clubs/deposits, messages/posts, themes/publishing, profile/settings, the rest.

## Tests that never run

1. **ios-ci.yml AppUnit shards run no real test.** `.github/workflows/ios-ci.yml:73-91` (the gate on PRs into `rc/**`) finds classes with `text.split()[1]`. For `final class X: XCTestCase` and `@MainActor final class X: XCTestCase` (951 of 952 declarations) that gives the word `class` or skips the line. Run against build 34 it prints: shard 0 `-only-testing:QuestifyAppUnitTests/ReviewedHookWiring2Base`, shard 1 `-only-testing:QuestifyAppUnitTests/class`, shards 2 and 3 exit with "shard N is empty". Result: on rc PRs, none of the 957 QuestifyAppUnitTests classes runs except one base class. The 4 Swift Testing files (for example `Tests/AppUnitTests/L18TopicSendLiveTests.swift`, `PlayerTimeZoneLiveTests.swift`) are never named either. CERTAIN. Repair: take the name as the token after `class`, accept leading attributes, or reuse `tools/check_test_shards.py` `test_classes()`. Owner: whoever owns CI (not a UI lead).
   - The nightly/dispatch run `ios-tests-hosted.yml` uses the four shard test plans (skip lists) and does run all classes. `tools/check_test_shards.py` on build 34: 0 errors, 16 warnings (new classes run in all 4 shards because the plans are stale; they do run).
