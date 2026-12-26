# Build 34: new code no test covers (review 1226)

Material: `git diff origin/ui/batch-1222-b32...origin/ui/batch-1222-b34-app` (a28438c00, 1347 commits, 790 source files outside dice) and PR heads 1592 (8bcc3aebd), 1593 (04bbab401), 1596 (c3581095f = 1592 + compile fix), 1601 (3f507c82d). Read with git only. Dice files ignored. "String check" = a Tests/ContractChecks script that only searches the source text; it is not coverage.

Test running, verified: every changed App, Core and AppUnitTests file is in its Xcode target. CheinUI test targets take their whole folder. CoreTests has no exclusions outside Linux.

## Faults found by reading

### Area 1: orders, payment and refunds

None of the four PRs touches this area.

- **O1. A second cancel cuts off the first** (build 34). LIKELY, P2.
  - Where: `CheinUI/Sources/L13Orders/OrderListView.swift:246-262`, `App/CheinDataL13OrdersLive.swift:137` (`runLifecycle`), `Core/OrderLifecycleCoordinator.swift:237-239` and `:290-295`.
  - Case: the list guards each order id with its own entry in a Set, but every cancel goes through the one shared coordinator. While row A's cancel is out, row B's `coordinator.load` calls `invalidateVisible()` and bumps `generation`. A's `stamp == self.generation` check then fails. A shows 结果未知 (outcome unknown), or a refusal, even when the server cancelled it, and the order can stay locked for this launch.
  - Tap path: Me tab → 我的订单 (My orders) → long-press an unpaid order → 取消订单 (Cancel order) → confirm, then the same on a second unpaid order at once.
  - Smallest repair: allow one write at a time per coordinator. Guard the list with `cancelling.isEmpty`, or give `runLifecycle` a single busy flag.
- **O2. A late refund retry reopens on old facts.** CERTAIN, P3.
  - Where: `CheinUI/Sources/L13Orders/RefundView.swift:517`.
  - Case: the "failed" retry reads `order.canRefund` from the copy taken before the reload. `reloadLive` and `quote.offersRefund` catch it right after.
- **O3. A receipt link can wait for the full network timeout.** LIKELY, P3.
  - Where: `App/OrderCenterEntryView.swift:208`, `OrderTradeNumberLink.resolve`.
  - Case: the 4-second clock only calls `read.cancel()`. If the read ignores cancellation, the link waits out the timeout before 我的订单 opens.
  - Repair: race the read against the clock and return the fallback when the clock fires.

Covered by real tests:
- `L13LiveMap.quote`, `receipt` and `completion` (VerificationPresentationAppTests, PlayerTimeZoneLiveTests).
- Core order lifecycle: lock release, refusal, unsettled answers, cancel after an account change (OrderLifecycleProductionTests).
- L13KeptWalletStore (L13TicketAccessTests).
- L12 `redeemOpen` and `recordStateCode` (L12OwnedPassReadTests).
- `seatProductsOpen` (TopicPurchaseCheckoutTests).

String checks only, not coverage: `releaseRefusedRefund`, `keptOwner`, `promoRefusal`, `catalogFailed`, `characterCardTopic`, PlayLiveShopStop.

## Tests that never run

1. **ios-ci.yml AppUnit shards run no real test.** `.github/workflows/ios-ci.yml:73-91` (the gate on PRs into `rc/**`) finds classes with `text.split()[1]`. For `final class X: XCTestCase` and `@MainActor final class X: XCTestCase` (951 of 952 declarations) that gives the word `class` or skips the line. Run against build 34 it prints: shard 0 `-only-testing:QuestifyAppUnitTests/ReviewedHookWiring2Base`, shard 1 `-only-testing:QuestifyAppUnitTests/class`, shards 2 and 3 exit with "shard N is empty". Result: on rc PRs, none of the 957 QuestifyAppUnitTests classes runs except one base class. The 4 Swift Testing files (for example `Tests/AppUnitTests/L18TopicSendLiveTests.swift`, `PlayerTimeZoneLiveTests.swift`) are never named either. CERTAIN. Repair: take the name as the token after `class`, accept leading attributes, or reuse `tools/check_test_shards.py` `test_classes()`. Owner: whoever owns CI (not a UI lead).
   - The nightly/dispatch run `ios-tests-hosted.yml` uses the four shard test plans (skip lists) and does run all classes. `tools/check_test_shards.py` on build 34: 0 errors, 16 warnings (new classes run in all 4 shards because the plans are stale; they do run).
