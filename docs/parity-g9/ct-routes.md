# G9-ct-routes：路由类核心单测修复

基线：parity/g1-integration 0b430fae9（CI run 46618330220 在 7c6025a19 上失败的 61 条断言中，本 lane 负责 26 条）。
后端核实：XXsocietyee/chengyin origin/feature/wave2-integrated-1130 ad19fcc4 与 origin/master 的 `@RequestMapping` / `@PostMapping`；MP 核实：chengyinhub-xcx 源码。

结论：26 条全部属于 (a) 预期行为变化，没有回归，没有修改产品代码，也没有放宽任何生产准入或资金开关。

| 测试 | 致因提交 | 结论 | 改动 | 提交 |
|---|---|---|---|---|
| AcceptanceR2TestHostRouteTests.testTopicEditRequestRoutesAreAdmittedOnProduction（3 条） | a1fc77109（G7 改标 `/api/topic/edit-requests/*` 为 .missing） | a：后端 ApiTopicController 没有 edit-requests 映射，MP 也不调用 | 改名为 `testTopicEditRequestRoutesAreRefusedOnProductionWithoutABackend`：生产拒绝，DEBUG/TEST E2E 主机仍放行；已登记退役理由 | 08f843d94 |
| ActivityPublishingPageReadinessTests.testCapabilityUsesLiveReadsAndKeepsMissingCreateRequestsHidden | a1fc77109（`/api/activity/create-requests/*` 改为 .missing） | a：后端没有控制器 | 期望改为 .missing，并加断言“生产拒绝” | 08f843d94 |
| CB93RouteAdaptationTests.testAdaptedRoutesAreTheLiveChinaPathsOnly（3 条） | a1fc77109（`/api/club/settlements`、`/api/join-request/submit`、`/api/space/leave` 改为 .missing） | a：后端只提供改写后的 `/api/club/settlement/summary`、`/join`、`/quit` | 原路径期望改为 .missing；改写目标仍断言在线且准入 | 08f843d94 |
| ChinaReviewedRouteCapabilityTests.testTemplatedAndConcreteRoutesRejectBarePrefixes（10 条） | a1fc77109（`/api/friend/channel-invite/*`、`team-invite/*`） | a：后端整族无 `/api/friend` 控制器，MP 不调用 | 期望改为 .missing，并加“生产拒绝”断言 | 08f843d94 |
| ChinaReviewedRouteCapabilityTests.testHiddenRoutesAreNotOfferedOnChinaOrWithoutAHost（L149 `/api/map/public-layers`，L156 `/api/friend/request`） | a1fc77109 | a：ApiMapController 只有 nearby/reverse-geocode/place-search/weather/geocode；没有 friend 控制器 | 期望改为 showsRoute == false | 08f843d94 |
| ExternalGameReviewClientTests.testGrantKeyFoldsTheCatalogGameID | 82eda3a66（backendAbsentGrantPaths 含 `/api/external-game/`） | a：后端没有 external-game 控制器，MP 不调用 | 断言授权仍有记录，但生产准入为 false | 08f843d94 |
| K60WorkshopContractTests.testLegacyPurchasedV1PathsAreLiveCatalogKeysButTrueGapsWithoutAProductionMapping | a1fc77109（`/api/workshop/purchased/install` 改为 .missing） | a：ApiWorkshopController.legacy() 映射了 list/detail/installed-text/detail（409），没有映射裸 install | 改名为 `testLegacyPurchasedV1PathsAreTrueGapsWithoutAProductionMapping`；install 期望 .missing，其余仍为 live；trueGap、无映射、无资金种类的断言不变；已登记退役理由 | 08f843d94 |
| NativeVerificationTests.testSignedCouponRoutesWholeCodeAndNeverAuthenticatesLocally | 9e3217e35（优惠券核销请求带 `scope=MERCHANT`） | a：MP pages/merchant/index/index.js:1587 `Object.assign({}, scan.data, { scope: 'MERCHANT' })` | 期望表单加入 `scope: MERCHANT` | 08f843d94 |
| PrivacyProtectionPageModelTests.testDeviceGrantWithoutAServerRowIsReady / testUnknownEventIsNotZeroAndLiteralZeroStaysZero（2 条）/ testMoneyWritesAndUsageRecordRouteStayOff | a1fc77109（`/api/compliance/usage-records` 改为 .missing） | a：ApiComplianceController 只有 `/consents`、`/consents/latest`；隐藏历史属于失败关闭 | 期望 usageRecordHistoryHidden == true，usageRecordCountText 返回 nil（不伪造 0）；`PrivacyProtectionNumberFact` 的“—/0”规则断言保留 | 08f843d94 |

说明
- 简报提到的 `docs/parity-g7/live-routes-missing-on-backend.txt` 在分支上的实际文件是 `docs/parity-g7/routes-confirmed-missing.txt`（337 条）和 `backend-absent-grant-paths.txt`。
- 资金开关断言（payment/payout/withdrawal/virtualGoods 均为 off）原样保留。
- 本地无法运行 Swift。新加的表达式都很短，期望值的类型已按 `ChinaReviewedRouteMark?` / `MerchantBusinessRequest.Body` 的声明核对。
- `tools/current_ci.py refresh --base 24bc3b297…` 与 `check` 均通过（PASS_CURRENT_SOURCE_LEDGER）。

STATUS: DONE — 本 lane 的 26 条断言已全部处理（全部为 a 类）。等 CI 在本分支确认，不合并。
