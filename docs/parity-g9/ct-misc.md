# G9-ct-misc：其余核心单测修复

基线：parity/g1-integration 397141a51（CI run 46618330220 在 7c6025a19 上失败的 61 条断言中，本 lane 负责 16 条：Profile*、TeamPageSecondPassTests、Template*、JourneyContentTests、HomeTopicFeedFactsTests、TicketWalletTests）。
MP 核实：XXsocietyee/chengyin origin/feature/wave2-integrated-1130 ad19fcc4 的 chengyinhub-xcx 源码。

结论：16 条都不是产品回归。15 条是对齐 MP 的预期行为变化，测试期望没跟上；1 条（HomeTopicFeedFacts）是测试自身的原始字符串写错。没有修改产品代码，没有放宽任何安全、失败关闭、资金或生产准入检查。没有改名或删除测试方法，所以不需要登记退役。

| 测试 | 致因提交 | 结论 | 改动 | 提交 |
|---|---|---|---|---|
| ProfileBoundPhoneTests.testPhoneIsNeverAnEditableDraftOrEncodedReplacementField；ProfileCasePictureRemovalTests.testExplicitRemovalWritesOnlyExistingEmptyCasePicsKey；ProfileCasePictureSubsetTests.testPayloadUsesOnlyExistingWireKeyAndPreservesOtherFields；ProfileCasePortfolioTests.testExplicitEditEncodesOnlyExactMisspelledBackendKeyAndBytes；ProfileContactQRRemovalTests（2 条）；ProfilePreferenceRemovalTests.testReviewMetadataIsNotEncodedAndOtherReplacementFieldsArePreserved（共 7 条） | 6f93d297b（昵称没改时不发 `name`） | a：MP pages/gerenziliao/gerenziliao.js:709 `name: userInfo.name === this._loadedProfileName ? undefined : userInfo.name`；避免默认昵称触发 NICKNAME_TAKEN | 期望键集合去掉 `name`（这些用例都没改昵称）；其余键与“不发手机号”的断言不变 | 2b28f9fc6 |
| ProfileInviteHistoryRouteTests.testPagesMustBeCanonicalPositiveIntegersAndRewardsStayFirstPage | 1fe2d4fe7（积分流水每页 200，最多读 8 页） | a：MP subpackageA/components/scene-member-invite-history/index.js:176-177 `POINT_PAGE_SIZE = 200`、`POINT_PAGE_CAP = 8` | 奖励第 2 页现在被接受（断言 page == 2），新增第 9 页仍拒绝；页码规范性断言不变 | 2b28f9fc6 |
| TeamPageSecondPassTests.testLoadedDetailPhaseUsesServerCountsAndFailureIsNotZero；testJoinIndexFixtureKeepsOmittedCountsUnknown（2 条） | 3a03059c5（两侧人数都缺时不画「当前成员」） | a：MP pages/team/utils/member-count.wxs:14 两侧都缺返回 ''，整栏不画 | 期望从 "—" 改为 nil；“不显示 0”的断言保留 | e7f60727e |
| TemplateAuthoringIntroReadModelTests.testSingleFlightAndCancelDropTheLateDocument | 8c03910b4（精选→热门→最新补满、按 id 去重） | a：MP pages/publish/template-intro/index.js:103 合并 recommendList / hotList / latestList。同一提交已改了 testFixtureRecommendedPoolKeepsCategoryAndSkipsOtherPools，漏了这条 | 期望 [11, 12] 改为 [11, 12, 99]；单飞与取消丢弃迟到结果的断言不变 | e7f60727e |
| TemplateSensorRehearsalTests.testPoorAccuracyAndDirectionChangeClearHold（2 条） | f68b774b6（罗盘不再按数值精度判定不准） | a：MP pages/playkit/components/playkit-compass/index.js:67-70 只把 Android 的字符串枚举当作读数不稳；iOS 的数值 accuracy 不表示精度，不阻止对准 | 精度 180 后期望 `.aligned` 且保持时长继续增加；“转向清零”断言不变。方法名保留（未改名） | e7f60727e |
| TicketWalletTests.testUnpagedBackendTableIsNotRepeatedAcrossPages | da2e124ac 与 3772d7aca 两条并行修复合并（`hasMore` 改为 `rows.count == pageSize`） | a：一页比 pageSize 长就是后端不分页的整张表，不再请求第 2 页；12 张票、无重复的断言不变。同文件 testUnpagedBackendRepeatingRowsDoesNotDuplicateTickets 已按 1 次请求断言 | 请求次数期望 2 改为 1 | e7f60727e |
| HomeTopicFeedFactsTests.testTierLabelAndStatsLine | 141de1e3b（测试新增） | 测试缺陷：`#", "subtitle":"★★★ 深度推理"#` 里的 `"#` 提前结束了原始字符串，JSON 少了收尾引号，解码报 Unexpected end of file | 改为 `##"…"##`，补上引号；期望值不变 | e7f60727e |
| JourneyContentTests.testBreakdownRowsAndHiddenDetailsFollowMiniProgram | d941d6e6d（检定明细逐行与「检定明细已隐藏」） | a：MP pages/play/utils/playkit-view.js:432-435 只要 `breakdown.skill.hidden` 就整张回执隐藏、明细为空；Swift 与 MP 一致，测试期望写错 | 隐藏 skill 的回执改为断言 detailsHidden 且无明细；另加不带隐藏 skill 的截顶用例，断言合成一行「条件修正」+2（playkit-view.js:455-462） | e7f60727e |

说明
- 本地无法运行 Swift。新加的表达式都很短；`memberCountText` 返回 `String?`、`ProfileInviteHistoryReadRoute.page` 为 `Int`、`TemplateSensorRehearsal.heldSeconds` 为 `Double`，均已按声明核对。
- `tools/current_ci.py refresh --base 24bc3b297…` 与 `check` 均通过（PASS_CURRENT_SOURCE_LEDGER）。

STATUS: DONE — 本 lane 的 16 条断言已全部处理（15 条 a 类，1 条测试缺陷修正，0 条产品回归）。等 CI 在本分支确认，不合并。
