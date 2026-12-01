# G9-ct2：最后 6 条核心单测失败

基线：parity/g1-integration 18143bbbc（CI run 46634436775，串行核心套件剩 6 条失败，清单见 origin/parity/g1-briefs `docs/parity-g9/core-test-failures-18143bbbc.txt`）。
后端核实：XXsocietyee/chengyin origin/master 与 origin/feature/wave2-integrated-1130 的控制器映射；MP 核实：同仓 `chengyinhub-xcx`。

结论：6 条都不是产品回归。都属于 (a)：要么之前的 lane 改测试时改错了期望，要么产品行为是有意修改的（后端/MP 证据或 owner 决定），要么是测试夹具的时序问题。本 lane 没有改产品代码，没有放宽任何生产准入、资金开关或失败关闭检查，没有给测试方法改名（不需要退役登记）。

| 测试 | 致因提交 | 结论 | 改动 | 提交 |
|---|---|---|---|---|
| AcceptanceR2TestHostRouteTests.testTopicEditRequestRoutesAreRefusedOnProductionWithoutABackend（`/api/topic/publish-status`） | 08f843d94（G9-ct-routes 把 `TestHostOnlyRouteAdmission.rawPaths` 四条全部断言为生产拒绝） | a（测试清单错了）：`GET /api/topic/publish-status` 有后端服务（两个分支的 ApiTopicStateKeyController.java:267，`@RequestMapping("/api/topic")` 下的 `@GetMapping("/publish-status")`），不在 `routes-confirmed-missing.txt` 里，路由表仍标为 `.liveInProduction`（P2-6，f85a43975）。只有三条 `edit-requests/*` 没有控制器 | 三条 edit-requests 断言 `.missing` 且生产拒绝；publish-status 断言 `.liveInProduction` 且生产准入；TEST 主机那段不变 | 47525b02e |
| CB93RouteAdaptationTests.testAdaptedRoutesAreTheLiveChinaPathsOnly（`/api/club/update`、`/api/topic/detail`，2 条） | 08f843d94（G9-ct-routes 要求五条改写源路径全部是 `.missing`） | a（测试期望错了）：后端确实不提供这两条（ApiClubController 只有 `/update-mine`、`/detail`；ApiTopicController 只有 `/update`、`/info-to-user`，没有 `/detail`），但 app 里没有任何调用点会发出它们（只有 `ChinaReviewedRouteAdaptation.routes` 提到）。所以它们从来不在 `marks` 调用点目录里（`callSiteCount` 固定为 996，G7 的 337 条清单里也没有）。如果硬加 `.missing` 行，996/349 两个计数都会变，还会多出两条不存在的调用点 | 增加 `uncatalogued` 集合：这两条期望 `nil`，另外三条仍期望 `.missing`；新增一条断言：五条源路径一律不能直接调用生产（失败关闭）。改写目标仍须在线且准入 | 47525b02e |
| ClubGovernanceServiceTests.testEveryJSONMutationBodyEqualsItsSourceBackedClosedFields | accead8a1（`issueGroupCode` 改为表单提交） | a，不是请求体格式错误：后端 `issueGroupCode(Long activityId)` 按普通请求参数绑定（ApiVerifyController.java:77-78），MP 用表单提交（pages/club/group-code/index.js:107）。如果发 JSON，服务端收到的是 `activityId=null`，团码永远签发不出来。CI 报“'D' 位于第 10 列”，原因是 multipart 请求体以 `--<UUID>` 开头：JSON 解析器先把它当数字读，读到第一个十六进制字母就报错。所有 JSON 编码的变更仍然产出合法 JSON。改回 JSON 会把这个 bug 带回来 | `usesForm` 的操作改为逐条检查 multipart 分段：分段数等于 `command.fields.count`，每个字段都有 `name="k"\r\n\r\nv\r\n`；JSON 操作仍做完整解码比对 | b5e951f31 |
| OwnerDecisionGuardTests.testOWND05aStatusAndUnbindWithoutANativeBind | f3c8ef282（owner 2026-12-01“v1 无内购”，`docs/parity-g9/noiap.md` 第 37 行） | a：转小程序绑定的提示现在要先过 `PayoutReceiverBridge.payoutOpen(session)`。打款关闭时这个提示也不显示，这是 owner 决定 | 守卫的源码锚点改为当前这一行；其余断言照旧：提示排在受控段之前，提示段带 `payoutReceiver.bind.mpOnly` 和 MP 路径且不启动任何请求，原生绑定需要微信 code 和打款区，解绑仍在打款区后面，文案目录条目还在 | e7a81e2a3 |
| WorkshopPurchasedContinuationRecoveryTests.testLateNetworkFailureCannotRestoreAnOldPageAfterFreshReload | 没有产品致因：7c6025a19（通过）到 18143bbbc（失败）之间，Core 只改了 `ClubGovernanceSyntheticFixtures.swift` 和新增的 `ReleaseCommerce.swift`，两者都不在已购读取的路径上；`WorkshopPurchasedBrowser/Service` 和这个测试自 02c68098f（11-25）以来没有改过 | a（测试夹具时序）：失败的只有 `wait()` 这一条；之后“旧页不会被恢复”的断言（`.empty`、没有行、没有游标、没有 issue）在同一次运行里都通过了，所以旧页保护没有回归。`Wire.send` 是 nonisolated 的，被暂停的读取要离开主 actor 才能到达它；在负载高的 runner 上，主 actor 上 1000 次空 `Task.yield()` 可能在它拿到线程之前就用完了 | `wait()` 每轮除了 yield 再睡 1 ms，最多 2000 轮（约 2 秒），读取始终没暂停仍然报 XCTFail；测试断言不变 | 7ddcfd56a |

说明
- 每次推送前都跑过 `python3 -B tools/current_ci.py refresh --base 24bc3b297046dda6a6d0d34c3226ac9a69203ebc` 和 `check`，结果都是 PASS_CURRENT_SOURCE_LEDGER。浅克隆需要先 `git fetch origin 24bc3b297…`，refresh 才能读到基线树。
- 本地不能运行 Swift。新加的表达式都很短，类型已对照声明核对：`ChinaReviewedRouteMark?`、`ClubGovernanceValue.text`、`AuthRequestBuilder.makeFormRequest` 的分段格式。
- 同类等待写法还有四处（WorkshopPaidInstall*、WorkshopPaidInstalledText*），本 lane 没有动；如果它们在 CI 上也失败，可以用同样的改法。

STATUS: DONE。6 条失败都已处理（全部为 a 类，无产品改动）。等 parity/g9-ct2 上的 CI 确认。不合并。
