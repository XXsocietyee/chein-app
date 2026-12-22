| Catalogue | Key | zh now | en now | Use |
|---|---|---|---|---|
|AccountDeregistrationPresentation|`c08.display.17`|原提现冻结金额（元）|Frozen withdrawal amount (CNY)||
|ApprovedReleaseHistory|`approvedRelease.history.refreshFailed`|本次状态查询失败。已保留原服务端回执，但尚未刷新当前审核状态。|The latest status check failed. The saved server receipt is retained; current approval has not been refreshed.|check|
|ApprovedReleaseOriginalRecovery|`recovery.known`|已保存的服务端回执|Saved server receipt|check|
|ApprovedReleaseOriginalRecovery|`recovery.releaseID`|已保存的不可变版本 ID|Saved immutable release ID|check|
|AuthEntry|`authEntry.gate.body`|城瘾在你主动开启漫游、或在游玩中确认开启定位后使用定位，用于到点打卡和记录足迹；锁屏或切到后台后仍记录，结束漫游、暂停或结束游玩即停止。首页在你授权定位后读取当前位置，仅用于推荐附近活动。向附近用户分享位置默认关闭，需另行单独同意；开启后展示街区模糊位置、昵称、头像及本次漫游信息，可随时关闭，关闭不影响自己的轨迹。拍照判定、识物成卡、NPC 对话和 AI 创作助手会把你提交的照片或文字发送给第三方模型服务商（DeepSeek）处理，声音复刻会把录音发送给阿里云语音模型（通义 CosyVoice）生成音色；照片与声音处理均需另行单独同意，结果仅用于本次功能。|Chein uses your location only after you start roaming or confirm location during play, to check in at points and record your trail. Recording continues while the screen is locked or the app is in the background, and stops when you end roaming or pause or end play. Home reads your current location only after you grant location access, and only to recommend nearby activities. Sharing your location with nearby users is off by default and needs separate consent; when on, it shows a blurred neighbourhood location, your nickname, avatar and this roam's information, and you can turn it off at any time without affecting your own trail. Photo judging, object cards, NPC chat and the AI creation assistant send the photos or text you submit to a third-party model provider (DeepSeek); voice cloning sends your recording to Alibaba Cloud's speech model (Tongyi CosyVoice) to create a voice. Photo and voice processing each need separate consent, and results are used only for that feature.|check|
|BackendErrorCatalog|`backendError.status.501`|此接口尚未实现，请改用其他操作。|That action isn't implemented yet. Try a different action.|check|
|BackendErrorCatalog|`backendError.code.GAME_AUTHORITY_CONFLICT`|执行权已变化，请重新确认。|Play authority changed. Confirm again.|check|
|BackendErrorCatalog|`backendError.code.MERCHANT_ENVIRONMENT_EXIT`|原请求的固定安全退出|The original request used the fixed safe exit.|check|
|BackendErrorCatalog|`backendError.code.POLICY_CHANGED`|服务端拒绝当前共享政策。已同步停止采集并清除接收位置。|The service refused the current sharing policy. Sharing stopped and the received location was cleared.|check|
|BackendErrorCatalog|`backendError.code.POLICY_UNAVAILABLE`|服务端拒绝当前共享政策。已同步停止采集并清除接收位置。|The service refused the current sharing policy. Sharing stopped and the received location was cleared.|check|
|BackendErrorCatalog|`backendError.code.RELATION_UNAVAILABLE`|服务端拒绝当前关系授权。已同步停止采集并清除接收位置。|The service refused this relationship. Sharing stopped and the received location was cleared.|check|
|BackendErrorCatalog|`backendError.code.WEBHOOK_ENDPOINT_PAUSED`|该 Webhook 端点已暂停，请恢复后再发送。|This webhook endpoint is paused. Resume it before sending again.|check|
|BackendErrorCatalog|`backendError.code.WEBHOOK_SIGNATURE_INVALID`|签名不匹配，请用端点密钥重新签名。|The signature doesn't match. Sign again with the endpoint secret.|check|
|BundleCommerce|`unit.status.HELD`|冻结中|On hold||
|CityAcquisition|`cityAcquire.quote.release`|冻结发布版本|Round ID||
|CityAcquisition|`cityAcquire.quote.expired`|此报价已过期，不能确认；须重新读取权威条件|This quote has expired. Get a new quote to continue.||
|CityAcquisition|`cityAcquire.title.paused`|点位暂停，期限冻结，原归属保留|Spot paused; hold time stopped and your claim kept||
|CityAcquisition|`cityAcquire.status.ready`|已读取权威资格与归属|Up to date||
|CityAcquisition|`cityAcquire.failure.changed`|成员、门店、权限、证据或冻结条件不再满足，本次未扣分。保留原任务，请重新读取当前状态或返回。|Your team, the store, your access or the round rules changed, so this claim no longer qualifies. You weren’t charged and your task is kept. Refresh or go back.||
|CityAcquisition|`cityAcquire.quote.currentRelease`|新取得只允许当前冻结发布。发布被替换后旧任务与资格保留，但不会跨发布扣分或映射到新地点。|You can only claim spots in the current round. If the round is replaced, your tasks are kept, but you’re never charged across rounds or moved to a new spot.||
|CityArrivalEvidence|`cityArrival.boundary`|本流程记录服务端挑战、本人提交和本店员工确认。商户确认不等于传感器证明，不自动通过任务、占领、扣积分或发奖。|You get a code, submit it, and store staff confirm you’re there. This isn’t a GPS check, and it doesn’t complete tasks, claim spots, use points or give rewards.|check|
|CityArrivalEvidence|`cityArrival.frozenBinding`|原冻结发布与轮次|Round and rules|check|
|CityArrivalEvidence|`cityArrival.expires`|服务端有效期截止|Code expires|check|
|CityArrivalEvidence|`cityArrival.staffBoundary`|只处理本店原冻结点位和当前本人提交。核对现场当事人展示的本次码并填写实际理由；不能给自己或所在队伍作证，不能代玩家提交。|Review only your store’s frozen points and personally submitted claims. Check the person’s presented code in person and record an actual reason. Do not attest for yourself or your own team, or submit for a player.|check|
|CityArrivalEvidence|`cityArrival.noPending`|暂无当前可核验的本人提交。过期、缺映射、暂停或权限不足不会被当作成功。|No currently reviewable personal submission. Expiry, missing bindings, pauses or missing authority are not success.||
|CityArrivalEvidence|`cityArrival.originalEvidence`|原始权威证据记录|Check-in record|check|
|CityArrivalEvidence|`cityArrival.confirm.ISSUE`|按当前已批准窗口和次数，申请一个仅供本人在此门店使用的服务端挑战。此操作尚不证明到场。|Get a code for you to use at this store. You can get a limited number per round, and each code expires. Getting a code doesn’t check you in yet.|check|
|CityArrivalEvidence|`cityArrival.status.initial`|读取后端原始事实后继续。|Refresh to continue.||
|CityArrivalEvidence|`cityArrival.sourceUnavailableHint`|新挑战当前不可提交。请检查队伍参与、门店可用性、挑战时限及次数，已有证据仍可回读。|You can’t get a new code right now. Check that your team is taking part, the store is open, and you have codes left this round. Past check-ins are still shown.|check|
|CityGame|`cityGame.lifecycle.frozen`|棋盘已冻结，无法进行新操作；进行中的结果仍会结算。|The board is frozen. No new actions can be taken; actions already in progress will still be settled.||
|CityGame|`cityGame.outcome.blocked`|因商户暂停、安全关闭或棋盘冻结而被阻止。|Blocked by a venue pause, safety closure or frozen board.||
|CityNeutralTask|`cityNeutral.release`|冻结规则版本|Rules version||
|CityNeutralTask|`cityNeutral.frozen`|冻结资格与配置|Rules for this round||
|CityNeutralTask|`cityNeutral.status.ready`|已读取真实冻结任务与团队状态。|Quizzes and your team are up to date.||
|CityOnsiteTask|`cityOnsite.release`|冻结规则版本|Rules version||
|CityOnsiteTask|`cityOnsite.frozen`|冻结资格与配置|Rules for this round||
|CityOnsiteTask|`cityOnsite.noTasks`|此冻结版本没有受支持的现场执行器。仅有标题和步骤不等于可执行任务；远程现场任务不会降级为现场。|No on-site tasks in this round yet.||
|CityOnsiteTask|`cityOnsite.status.ready`|已读取真实冻结任务与团队状态。|Tasks and your team are up to date.||
|CityPlayerRules|`cityRules.boundary`|完整查看当前冻结版本的已发布规则原文与公开政策。查看不会加入队伍、接受报价或授权任何游戏动作。|The full rules and policies for this version of the city game. Reading them doesn't join a team, accept an offer or start any game action.||
|CityPlayerRules|`cityRules.field.rulesHash`|冻结内容哈希|Rules fingerprint||
|CityPlayerRules|`cityRules.value.CURRENT_FROZEN_RELEASE_ONLY`|仅限当前冻结版本|This version of the rules only|check|
|CityTaskHistory|`cityHistory.hash`|冻结内容 hash|Content ID||
|CityTaskHistory|`cityHistory.attempts`|已用尝试 / 冻结上限|Tries used / allowed||
|CityTaskHistory|`cityHistory.task.exhausted`|冻结尝试次数已用尽|No tries left||
|CityValue|`cityValue.factsNotice`|事实分页固定在同一快照。重试不漏项不重复；迟到事实需重新查询。无玩家姓名、位置或答案。|Fact pages stay on one immutable snapshot. Retries neither skip nor duplicate rows; late facts require a new query. No player names, locations or answers are shown.|check|
|CityValue|`cityValue.query`|读取新事实快照|Read a new fact snapshot||
|CityValue|`cityValue.readBack`|回读已保存报表|Read saved report|check|
|CityValue|`cityValue.refreshVisit`|回读真实访问状态|Refresh visit|check|
|ClubOpsEvent|`clubOpsEvent.refund.pending`|退款状态待回读|Checking refund status…|check|
|ClubProfileLocalDraft|`localDraft.awaitingOriginalResult`|原保存结果尚未确认。草稿已保留且不会重放；当前资料相同也不代表原写入已确认，原保护锁仍保留。|We haven’t confirmed whether your last save went through. Your draft is kept and won’t be sent again.|check|
|ClubProfileLocalDraft|`localDraft.acknowledgedNeedsReadback`|原保存已确认，须回读匹配的当前资料后才能清除此条草稿；不会再次发送保存。|Your save went through. The draft will be cleared once the club details are reloaded and match. Nothing will be saved twice.|check|
|ClubProfileLocalDraft|`localDraft.saved`|保存已确认并已回读当前资料，此条本机草稿已清除。|Saved. Club details updated and the draft was cleared.|check|
|CollectSetValidation|`collectSet.validation.originalContract`|原草稿的套组、点位标识、组数或大小不符合保存合同，请返回原编辑器核对；未写入修改。|The draft’s sets, node identifiers, group count or size do not meet the original save contract. Check the original editor. No changes have been written.||
|DesignR1Merchant|`r1merchant.signing.line`|收款服务商的签约页面只能在微信里打开。|The payment provider's signing page only opens inside WeChat.|check|
|FreeExploreBundleLaunch|`refundHold.REJECTED_HELD`|退款未通过，权益暂时冻结|The refund was not approved. The pass is on hold.||
|FreeExploreBundleLaunch|`refundHold.MANUAL_REVIEW_HELD`|退款人工处理中，权益暂时冻结|The refund is in manual review. The pass is on hold.||
|GrowthValidation|`growthValidation.fields`|成长配置包含原合同之外字段；请核对原配置，不会自动删除。|Growth contains fields outside the original contract. Check the original configuration; no fields are deleted automatically.|check|
|InstalledDraftRehearsal|`installedRehearsal.fullSnapshot`|完整已保存快照|Full saved snapshot|check|
|InstalledDraftRehearsal|`installedRehearsal.draftHash`|已保存草稿哈希|Saved draft hash|check|
|InstalledDraftRehearsal|`installedRehearsal.contentHash`|安装内容哈希|Installed content hash|check|
|InstalledDraftRehearsal|`installedRehearsal.termsHash`|许可条款哈希|Licensed terms hash|check|
|InstalledDraftRehearsal|`installedRehearsal.bindingHash`|安装绑定哈希|Installed bindings hash|check|
|MapPublicLayers|`mapPublicLayers.withheldCount`|因缺少权威版本/状态而保留未渲染的条目数|Withheld incomplete items|check|
|MemberScoreAppealList|`score.detail.boundary`|此页只读原会话结论，不开新局、不重发请求、不改变分数。原提交结果未知时仍须沿原请求回读。|This page only shows the round result. It doesn't start a round, resend anything or change your score.|check|
|MerchantAICommerce|`merchantAICommerce.gate.ledger`|奖励账本回读|Reward ledger readback|check|
|MerchantAICommerce|`merchantAICommerce.gate.orders`|订单行回读|Order line readback|check|
|MerchantAICommerce|`merchantAICommerce.gate.staff`|门店员工权限回读|Store staff scope readback|check|
|MerchantAICommerce|`merchantAICommerce.order.awaiting`|服务端已确认支付，等待门店履约。|Paid on the server; waiting for store fulfilment.|check|
|MerchantAICommerce|`merchantAICommerce.order.checkServer`|请以服务端最新订单状态为准。|Check the latest order status from the server.|check|
|MerchantAnchorReadRecovery|`known`|原保存已核实；当前信息另行读取。|Verified original save; current information is read separately.||
|MerchantAuthoring|`merchantAuthoring.preview`|回读玩家实际使用内容|Read back the facts used by players|check|
|MerchantAuthoring|`merchantAuthoring.review.unknown`|审核结果未知，请回读审核状态，不代表已批准|Review outcome unknown. Read the review status; this does not mean approval.|check|
|MerchantAuthoring|`merchantAuthoring.theme.factReadOnly`|此处只能读取商家已确认的事实。仅审核主题角色与剧情，不代商家确认库存、价格或结算账户。|Store facts are read-only here. Review the theme characters and plot, not inventory, prices or settlement accounts.|check|
|MerchantAuthoring|`merchantAuthoring.theme.confirmReject`|确认拒绝此修订并提交所填原因？商家可回读原因并修改后重提。|Reject this revision with the reason shown? The merchant will read this reason and submit a new revision.|check|
|MerchantAuthoring|`merchantAuthoring.theme.settled`|已回读确认本次审核决定；发布仍由商家另行操作。|The exact review decision was confirmed by server readback. Publication remains a separate merchant action.|check|
|MerchantAuthoring|`merchantAuthoring.environment.title`|游戏环境快照|Game environment snapshot|check|
|MerchantAuthoring|`merchantAuthoring.environment.explanation`|读取已发布版本的服务端判定记录；这不是实时预报或安全保证。|Read the server-recorded decision for the published version. This is not a live forecast or a guarantee of safety.|check|
|MerchantAuthoring|`merchantAuthoring.environment.snapshot`|快照编号|Snapshot ID|check|
|MerchantAuthoring|`merchantAuthoring.environment.continue`|本次快照有已审核可用分支|Approved branch available for this snapshot|check|
|MerchantAuthoring|`merchantAuthoring.environment.provider`|批准的来源提供方|Approved provider|check|
|MerchantAuthoring|`merchantAuthoring.environment.timezone`|服务端时区|Server time zone|check|
|MerchantAuthoring|`merchantAuthoring.environment.notLoaded`|尚未读取当前快照，请勿假定游戏可用。|No current snapshot loaded. Do not assume the game is available.|check|
|MerchantAuthoring|`merchantAuthoring.player.noCompletionClaim`|发布内容或 NPC 回复不代表通关、奖励或核销。安全退出仍由服务端决定。|A publication or NPC reply is not proof of game completion, rewards or redemption. Safety exits remain controlled by the server.|check|
|MerchantAuthoring|`merchantAuthoring.player.acknowledged`|已回读终态并关闭本地待确认记录，没有发送新请求。|The terminal result was read and its local pending marker was closed. No new request was sent.|check|
|MerchantAuthoring|`merchantAuthoring.player.closeExplanation`|仅移除本地待确认标记，不删除服务端回复，也不再次调用 AI。新问题需要另行明确发送。|Only this local pending marker will be removed. The server reply is not deleted, and AI will not be called again. Any new question is a separate explicit action.|check|
|MerchantAuthoring|`merchantAuthoring.player.fixedExit`|原请求的固定安全退出|Original fixed safety exit|check|
|MerchantAuthoring|`merchantAuthoring.player.replyReady`|原 NPC 回复已回读|Original NPC reply is available|check|
|MerchantAuthoring|`merchantAuthoring.player.configuration`|该只读接口尚未独立启用，对话或编辑权限不会自动启用它。|This read endpoint has not been independently enabled. Chat or authoring approval does not enable it.|check|
|MerchantAuthoring|`merchantAuthoring.themeChoice.unavailable`|权威主题列表暂不可用，不代表你没有权限。服务恢复后请刷新，当前草稿保持未发布。|The authoritative theme list is unavailable. This is not proof that you have no permission. Refresh when the service is available; this draft stays unpublished.|check|
|MerchantAuthoring|`merchantAuthoring.withdraw.originalConfirmed`|服务端已确认本次原撤回请求。|The server confirmed this original withdrawal request.|check|
|MerchantAuthoring|`merchantAuthoring.withdraw.publicConfirmed`|公开回读已确认此指定版本不可用，未返回内容。|Public readback confirms this exact release is unavailable and returns no content.|check|
|MerchantAuthoring|`merchantAuthoring.withdraw.publicPending`|撤回记录已确认，公开回读尚未确认；可再次查询，不会重复撤回。|Withdrawal is recorded. Public readback is not yet confirmed; query it again without repeating withdrawal.|check|
|MerchantAuthoring|`merchantAuthoring.generated.readOnly`|这是只读原生成结果，不是当前编辑稿，也不代表审核或发布通过。编辑前需单独读取当前草稿。|Read-only original output. This is not the current editor or proof of approval or publication. Open the current draft separately to edit.|check|
|MerchantAuthoring|`merchantAuthoring.generated.hash`|原产出校验值|Original output hash|check|
|MerchantAuthoring|`merchantAuthoring.generated.currentUnavailable`|未能读取当前草稿。原结果仍为只读，请重试读取，不会重新生成。|The current draft could not be read. The original stays read-only; retry reading without generating again.|check|
|MerchantAuthoring|`merchantAuthoring.finite.boundary`|只编辑已批准分支的正文和选择理由。正文加主线渲染后最多 160 个字符；仅可使用勾选的时段和天气占位符。不改任务条件、路线、时限、奖励或商品承诺。|Edit copy and selection reasons only for approved branches. Canonical plot plus rendered copy is limited to 160 Unicode code points. Use only selected time/weather placeholders. Do not change task conditions, routes, time limits, rewards, or product commitments.|check|
|MerchantAuthoring|`merchantAuthoring.finite.environment`|天气只来自服务端已批准且未过期的观测。缺失或严重天气固定安全退出；此配置不授权获取位置。|Weather comes only from approved, fresh server observations. Missing or severe weather keeps the fixed safe exit. This configuration does not authorize location access.|check|
|MerchantAuthoring|`merchantAuthoring.finite.legacy`|此稿沿用原合同，尚未配置有限分支 v1。原发布不会被自动改写。|This draft uses the existing contract, not finite branches v1. Existing releases are never automatically rewritten.|check|
|MerchantAuthoring|`merchantAuthoring.finite.invalid`|有限分支版本或正文无效。检查全部分支正文、理由、变量和 160 字符限制；未知版本只读保留，不降级覆盖。|Invalid finite-copy version or content. Check every branch, reason, variable, and the 160-code-point limit. Unknown versions stay read-only and are not overwritten with legacy content.|check|
|MerchantAuthoring|`merchantAuthoring.finite.frozen`|这是本次审核或此发布版本的冻结正文。模型只能返回指定分支及原理由，不能生成新规则或改写正文。|This is the frozen copy for this review or release version. The model may return only the designated branch and original reason, not new rules or rewritten copy.|check|
|MerchantAuthoring|`merchantAuthoring.admission.scope`|只读查看本创作数据库内的 W05 准入，不代表全平台 AI 或费用治理。|Read-only W05 authoring capacity in this authoring database. It is not platform-wide AI or billing governance.|check|
|MerchantAuthoring|`merchantAuthoring.history.original`|原保存版本|Original saved revision|check|
|MerchantAuthoring|`merchantAuthoring.history.readOnly`|这是只读历史记录。原审核意见不代表当前发布批准，编辑前须明确读取当前草稿。|This is a read-only historical record. Recorded reviews are not current publication approval. Open the current draft explicitly to edit.|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.originalPriceOnly`|仅编辑既有 SKU 供给。所示价格仅供参考，保存保留服务端当前价格，不上架或售卖商品。|Edit existing SKU supply only. Displayed prices are reference values; saving preserves the current server prices and does not list or sell the product.|check|
|MerchantDeskSkuSupply|`merchant.desk.review.recover`|回读原提交结果|Read original entry result|check|
|MerchantDeskSkuSupply|`merchant.desk.review.refresh`|回读当前审核结果|Read current review result|check|
|MerchantDeskSkuSupply|`merchant.desk.review.public.available`|服务端确认当前商品与资格同版本可公开。|The server confirms that publication is allowed for the current product revision and its associated qualification revision.|check|
|MerchantDeskSkuSupply|`merchant.evidence.recover`|回读原补证请求|Check original extra-evidence|check|
|MerchantDeskSkuSupply|`merchant.evidence.image.recover`|回读原图片上传|Check the original image upload|check|
|MerchantDeskSkuSupply|`merchant.desk.retail.notProvided`|服务端尚未提供批准零售价值。|The server has not provided an approved retail value.|check|
|MerchantDeskSkuSupply|`merchant.desk.retail.hash`|原批准快照摘要|Original approved snapshot hash|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.currentLoading`|原保存回执已确认，正在读取当前规格…|The original save is confirmed. Reading the current SKU…|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.currentSelectProduct`|原保存回执已确认。旧记录未保存商品标识，请从原列表选择对应商品和规格以读取当前状态。|The original save is confirmed. This older record has no product identity. Select its product and SKU from the original list to read the current state.|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.currentUnavailable`|原保存回执已确认，但当前规格读取未完成。请仅重读，不要重复保存。|The original save is confirmed, but the current SKU could not be read. Retry the read only; do not save again.|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.currentTitle`|服务端当前规格（不是原回执）|Current server SKU (not the original receipt)|check|
|MerchantDeskSkuSupply|`merchant.desk.sku.referencePriceLabel`|参考价格 · 保存保留服务端当前价格|Reference price · current server prices are preserved|check|
|MerchantGameNode|`merchantGameNode.write.authorityConflict`|本局权威版本已更新，请刷新|This game has a newer authoritative version. Refresh.||
|ModInstallation|`modInstallation.bindingHash`|冻结绑定哈希|Frozen binding hash|check|
|ModInstallation|`modInstallation.bindingsBoundary`|仅可选择服务端验证属于本人门店的资源。必须选择真实锚点地点，并填齐全部必需占位。|Only server-verified resources belonging to your store are selectable. Every required placeholder and a real anchor POI must be selected.|check|
|ModInstallation|`modInstallation.boundary`|购买仅获得授权。安装只创建原生私有草稿，不会发布，也不会变成可执行内容。|A purchase is only a license. Installation creates a private native draft, not published or executable content.|check|
|ModInstallation|`modInstallation.contentHash`|冻结内容哈希|Frozen content hash|check|
|ModInstallation|`modInstallation.facts.boundary`|这里只确认此版本草稿中的门店事实。修改内容后必须重新确认。主题内容审核与 W02 发布仍是独立必需步骤，授权源模板不得在公共广场转售。|This confirms only the merchant facts in this exact draft. Any content edit requires confirmation again. Theme/content review and W02 publication remain separate required steps. The licensed source cannot be resold in the public marketplace.|check|
|ModInstallation|`modInstallation.facts.confirm`|确认此草稿哈希的事实|Confirm facts for this draft hash|check|
|ModInstallation|`modInstallation.facts.confirmed`|此草稿哈希对应的事实已确认|Facts confirmed for this exact draft hash|check|
|ModInstallation|`modInstallation.facts.draftHash`|当前草稿内容哈希|Current draft content hash|check|
|ModInstallation|`modInstallation.facts.unknown`|事实确认可能已送达服务端，请先读取当前事实再继续。|Fact confirmation may have reached the server. Read the current facts before another confirmation.|check|
|ModInstallation|`modInstallation.gate.W02_PUBLISH`|必需关卡：独立 W02 发布|Required gate: separate W02 publication|check|
|ModInstallation|`modInstallation.kind.NPC`|角色占位|NPC placeholder|check|
|ModInstallation|`modInstallation.kind.POI`|地点占位|POI placeholder|check|
|ModInstallation|`modInstallation.kind.ROUTE_ENTRY`|路线入口占位|Route-entry placeholder|check|
|ModInstallation|`modInstallation.kind.SITE`|场地占位|Site placeholder|check|
|ModInstallation|`modInstallation.kind.SKU`|商品占位|SKU placeholder|check|
|ModInstallation|`modInstallation.missingResource`|此必需占位暂无可选资源，请先在门店中补齐，再重新加载。|No eligible resource is available for this required placeholder. Add it to the store, then reload.|check|
|ModInstallation|`modInstallation.noPlaceholders`|此版本没有额外占位，仍须选择本人门店和锚点地点。|This version has no additional placeholders. The store and anchor POI are still required.|check|
|ModInstallation|`modInstallation.region`|服务端地区|Authoritative region|check|
|ModInstallation|`modInstallation.serverError`|服务端错误码|Server error code|check|
|ModInstallation|`modInstallation.termsHash`|冻结条款哈希|Frozen terms hash|check|
|ModInstallation|`modInstallation.error.preflightRejected`|服务端预检已明确拒绝，未创建草稿。请刷新并重新选择当前资源。|The server rejected preflight before creating a draft. Refresh and choose the current resources again.|check|
|ModInstallation|`modInstallation.previewContent`|已绑定的原生内容预览|Bound native content preview|check|
|ModInstallation|`modInstallation.field.validationMethod`|原生验证方式|Native validation method|check|
|ModInstallation|`modInstallation.graph.title`|完整原生节点图|Complete native graph|check|
|ModInstallation|`modInstallation.qaEdit.invalid`|题目不符合文本单选/多选合同，请检查题干、选项与正确答案|Check the question text, options and exact answer set.|check|
|ModInstallation|`modInstallation.qaEdit.rejected`|服务端拒绝本次修改，没有保存。请读取最新草稿后重新预览|The server rejected this edit without saving. Read the latest draft and review again.|check|
|ModInstallation|`modInstallation.templateEdit.locked`|此草稿已离开可编辑私有状态；这里只读展示原审核状态，不改动已发布运行版本。|This draft is no longer privately editable. Current review status is read-only; published runtime versions are not changed.|check|
|ModInstallation|`modInstallation.templateEdit.auditStatus`|原审核状态：0 待审，1 通过，2 驳回，3 升级，4 已取消。审核通过不等于 W02 商业发布。|Original review: 0 pending, 1 approved, 2 rejected, 3 escalated, 4 canceled. Approval is not W02 commercial publication.|check|
|ModInstallation|`modInstallation.templateEdit.graphReadOnly`|已编译原生图仅供完整查看，本页不修改图节点、边或结果语义。|The compiled native graph is shown in full but is read-only here. Nodes, edges and outcome semantics are preserved.|check|
|ModInstallation|`modInstallation.templateEdit.reviewBoundary`|保存不会自动审核或发布。事实确认须对应最新完整快照；提交审核另需已批准的提审接口配置，仅创建原审核任务并保持未上架，后续仍遵循原审核与 W02。|Saving never approves or publishes. Fact confirmation must match the latest full snapshot. Review submission requires a separate approved review configuration, creates the original review task and stays unpublished; original review and W02 still apply.||
|ModInstallation|`modInstallation.templateEdit.fullSnapshot`|完整原审核快照|Full original review snapshot|check|
|ModInstallation|`modInstallation.templateEdit.invalid`|内容未通过本页文本合同校验，请检查必填项与长度。|Content does not meet this text-edit contract. Check required fields and lengths.|check|
|ModInstallation|`modInstallation.originalRecovery.historySection`|服务端本人原安装历史|Your original server installation history|check|
|ModInstallation|`modInstallation.nativeReceipt.qaCorrect`|服务端判定：答对|Your answer was correct|check|
|ModInstallation|`modInstallation.nativeReceipt.qaIncorrect`|服务端判定：未答对|Your answer wasn't correct|check|
|ModInstallation|`modInstallation.nativeReceipt.step`|服务端记录步骤|Current step|check|
|ModSettlement|`modSettlement.qualification.channelUnknown`|此接口不提供商户渠道、税务政策或付款开关的开放状态，不能把资格记录当成渠道已配置。正式批准与配置仍需运营确认。|This endpoint does not expose merchant-channel, tax-policy or payout-switch readiness. Eligibility is not proof that the channel is configured; operations must confirm formal approval and configuration.||
|ModSettlement|`modSettlement.frozen`|争议或风险冻结|Dispute or risk hold||
|ModSettlement|`modSettlement.frozenExplanation`|冻结不抹去已发生的付款。退款、拒付、债务及解冻由运营按正式流程核对。|A hold does not erase a completed payment. Operations must reconcile refunds, chargebacks, debt and release under the approved process.||
|ModSettlement|`modSettlement.confirmedAmount`|服务方确认已付金额|Provider-confirmed paid amount||
|ModSettlement|`modSettlement.reserveExplanation`|这是草稿时的保留款快照，不是当前可提余额。到期释放也须重新准备并人工批准。|This is the reserve snapshot at draft time, not the current withdrawable balance. Release at maturity still requires a new draft and human approval.||
|ModSettlement|`modSettlement.providerResult`|服务方结果编号|Provider result ID||
|ModSettlement|`modSettlement.readbackOnly`|刷新只会查看这笔结算已保存的结果，不会重新付款，也不会更换编号。与支付机构的对账由运营另行处理。|Refreshing only shows the saved result for this settlement. It never pays again or changes the reference number. Reconciliation with the payment provider is handled separately by operations.||
|ModSettlement|`modSettlement.reviewBoundary`|这里只展示结算记录已经持久化的审核状态。后台待审任务、审核意见与预计处理时间未由作者接口提供，不会编造进度。|This shows only the review state persisted on the settlement. Pending workbench tasks, reviewer comments and estimates are not exposed by the creator API and are not invented.||
|ModSettlement|`modSettlement.issue.malformed`|回包与当前作者或 MOD 结算契约不一致，已拒绝显示，未作任何付款推断。|The response does not match this creator or the MOD settlement contract. It was not displayed and no payment status was inferred.||
|ModSettlement|`modSettlement.issue.notFound`|此记录不存在、不属于当前作者，或后端读取接口尚未开放。未显示其他人的记录。|The record is unavailable, belongs to another creator, or the backend read route is not deployed. No other creator’s records are displayed.||
|ModSettlement|`modSettlement.state.UNKNOWN`|服务方结果未知|Provider result unknown|check|
|ModSettlement|`modSettlement.state.PENDING`|服务方处理中，尚未确认已付|Provider processing, not confirmed paid|check|
|ModSettlement|`modSettlement.state.SUCCEEDED`|服务方已确认付款成功|Provider confirmed payment success|check|
|ModSettlement|`modSettlement.state.FAILED`|服务方已确认付款失败|Provider confirmed payment failure|check|
|ModSettlement|`modSettlement.explanation.APPROVED`|草稿已批准。独立付款发起审批、渠道/政策和最新资格检查仍由服务端执行。|The draft is approved. Separate dispatch approval, channel/policy and current eligibility checks still apply on the server.|check|
|ModSettlement|`modSettlement.explanation.SUBMITTING`|原意图已持久化。可能正在提交或提交后中断，运营须沿原编号核对，不重新付款。|The original intent is durable. Submission may be in progress or interrupted; operations must reconcile that same key without resubmitting.|check|
|ModSettlement|`modSettlement.explanation.PENDING`|服务方尚未给出最终付款结果，不能把处理中金额计为已付。|The provider has not returned a final result. Processing amounts are not confirmed paid.|check|
|ModSettlement|`modSettlement.explanation.SUCCEEDED`|此状态来自服务方权威结果。后续退款、拒付或冻结仍可能产生待处理义务。|This state comes from an authoritative provider result. Later refunds, chargebacks or holds can still create outstanding obligations.|check|
|ModSettlement|`modSettlement.explanation.FAILED`|服务方确认终态未付款。任何新的结算均需重新准备并人工审批，本页不会重试付款。|The provider confirmed a terminal unpaid result. A new settlement requires a new draft and human approval; this page never retries payment.|check|
|ModSettlement|`modSettlement.explanation.CANCELLED`|这是发起付款前的本地取消，不是向服务方撤回已支付款项。|This is a local cancellation before submission, not a reversal of money already paid by the provider.|check|
|ModSettlement|`modCreatorIncome.boundary.refunds`|退款和拒付只显示已确认的累计；支付渠道仍可能有未结束的争议。|Refunds and chargebacks show confirmed totals only. A dispute can still be open with the payment provider.|check|
|ModUpgrade|`modUpgrade.oldContentHash`|原内容哈希|Original content hash|check|
|ModUpgrade|`modUpgrade.oldTermsHash`|原条款哈希|Original terms hash|check|
|ModUpgrade|`modUpgrade.boundary`|原许可证、原私有草稿与进行中的活动保持不变。升级仅按另行授权的准确版本创建独立私有草稿，不发布，也不迁移活动。|Your original license, private draft and running activity stay unchanged. Upgrading creates a separate private draft under a separately authorized exact version; it does not publish or migrate activity.|check|
|ModUpgrade|`modUpgrade.ordering.NEWER_PACKAGE_VERSION`|服务端确认的更高软件包版本|Newer package version, verified by the server|check|
|ModUpgrade|`modUpgrade.targetContentHash`|所选内容哈希|Selected content hash|check|
|ModUpgrade|`modUpgrade.targetTermsHash`|所选条款哈希|Selected terms hash|check|
|NativeAttributeAuthor|`nativeAttribute.readback`|读取权威结果|Read authoritative result||
|NativeAttributeAuthor|`nativeAttribute.leaveTitle`|保留本地稿并关闭？|Keep local draft and close?||
|NativeAttributeAuthor|`nativeAttribute.leaveMessage`|本地修改和结果未知的请求会保留。再次打开时先核对原项目来源。|Local edits and requests with unknown outcomes are retained. Reopening verifies the original project source.||
|NativeAttributeAuthor|`nativeAttribute.projectReview`|继续原项目流程？|Continue the project flow?||
|NativeAttributeAuthor|`nativeAttribute.persistScope`|保留范围|Persistence||
|NativeAttributeAuthor|`nativeAttribute.unknown`|结果待确认，本地稿已保留。请继续查看结果。|The result isn’t confirmed yet. Your local edits are kept. Keep checking the result.||
|NativeAttributeAuthor|`nativeAttribute.restoredSourceChanged`|发现已保留本地稿，但身份或来源版本已变化。请核对后恢复。|A local draft exists, but its identity or source changed. Verify before restoring.||
|NativeAttributeAuthor|`nativeAttribute.inspectionOnly`|已读取当前内容；它不能证明此前未知请求已结束。本地稿继续保留。|Current content was read. It cannot settle the earlier unknown request. Local edits remain retained.||
|NativeAttributeAuthor|`nativeAttribute.restoreLocal`|核对来源并恢复本地稿|Verify source and restore local draft||
|NativeAttributeAuthor|`nativeAttribute.persist.topic`|跨局保留|Persist across runs||
|NativeAttributeAuthor|`nativeAttribute.addDefinitionDraft`|添加扩展属性本地稿|Add extended attribute local draft||
|NativeAttributeAuthor|`nativeAttribute.extensionLocalOnly`|范围、显示、排序、持久范围和事件规则目前仅保存在本地稿。当前项目接口尚不能保存这些扩展配置。|Ranges, presentation, ordering, persistence and event rules currently remain in the local draft. The current project API cannot save these extensions.||
|NativeAttributeAuthor|`nativeAttribute.extensionWriteMissing`|当前注册接口不能保存扩展属性配置。内容已保留在本地稿；未向服务器提交。|The current registration API cannot save extended attribute configuration. It remains in the local draft and was not submitted.||
|NativeAttributeAuthor|`nativeAttribute.modulePreflight`|读取原项目模组预检查|Read original module preflight||
|NativeAttributeAuthor|`nativeAttribute.originalReportNeeded`|已完整保留原项目预检查响应。原项目报告视图接入后可查看；此响应不表示保存或发布成功。|The original preflight response is retained in full. Its original project report view is required for display. This response does not confirm a save or publication.|check|
|NativeAttributeAuthor|`nativeAttribute.mixedBatch`|本次同时编辑了原注册键和完整属性；当前合同不能把它们作为一笔保存。已保留全部本地稿，不会自动拆成多笔请求。|This edit mixes legacy registrations and full definitions. The contract cannot save them atomically. All local edits remain retained; no split requests are sent.||
|NativeChannel|`channel.invitation.recover`|回读原结果|Read original result|check|
|NativeChannel|`channel.invitation.review`|核对原操作与已冻结内容|Review the original action and frozen content|check|
|NativeChannel|`channel.invitation.currentState`|服务端当前状态|Current server state|check|
|NativeChannel|`channel.invitation.termsInformation`|此处为已发布加入条款，并非同意记录。加入后须回读并逐条同意原规则承诺；提交时由原服务端复核资格。|These are published joining terms, not a consent record. After joining, read and accept the original assigned rules. The original writer rechecks eligibility.|check|
|NativeChannel|`channel.invitation.resultConfirmed`|原结果已确认。当前成员资格另行回读。|Original result confirmed. Current membership is read separately.|check|
|NativeChannelAppealDetails|`unknown`|原服务未提供|Not provided||
|NativeChannelNotification|`notification.global.serverFallback`|当前服务端回落|Current server fallback|check|
|NativeChannelNotification|`notification.global.overrideBoundary`|这里只列服务端返回且当前仍有权访问的覆盖；不会把空列表解释为所有频道都已开启。|Only overrides returned by the server and still accessible are listed. An empty list does not mean all channels are enabled.|check|
|NativeChannelNotification|`notification.editor.boundary`|静音不会退出频道或改变成员权限。部分必须送达的业务提醒遵循服务端规则。|Muting does not leave a channel or change membership permissions. Some mandatory business alerts follow server rules.|check|
|NativeChannelProgress|`archiveUnavailable`|历史快照暂不可用。|The historical snapshot is unavailable.|check|
|NativeConditionAuthor|`nativeCondition.readOnly`|保留原语法供查看；编辑需要兼容的作者合同。|The original syntax is preserved for review. Editing requires a compatible author contract.||
|NativeConditionAuthor|`nativeCondition.issue.totalLimit`|路线表达式总量超过原后端上限。|The route exceeds the original expression budget.|check|
|NativeConditionAuthor|`nativeCondition.issue.declarations`|变量声明结构或数量不符合原后端合同。|Variable declarations exceed the original shape or size limit.|check|
|NativeConditionAuthor|`nativeCondition.issue.readonly`|此系统事实只读，不能声明初值或配置写入。|This fact is read-only. Do not declare an initial value or write an effect.|check|
|NativeConditionAuthor|`nativeCondition.issue.conditionLimit`|条件树深度或节点数超过原后端上限。|The condition tree exceeds the original depth or node limit.|check|
|NativeConditionAuthor|`nativeCondition.issue.backendDependency`|原后端仍缺此操作的权威适配合同。|The original backend still lacks this operation’s authority adapter.|check|
|NativeConditionAuthor|`nativeCondition.issue.planLimit`|消耗方案数量超过原后端上限。|The consumption plan count exceeds the original limit.|check|
|NativeConditionAuthor|`nativeCondition.issue.effectLimit`|效果树深度或节点数超过原后端上限。|The effect tree exceeds the original depth or node limit.|check|
|NativeConditionAuthor|`nativeCondition.issue.templateContract`|缺少原模板递归语法与私有作者回读合同。|The recursive template consumer and private author readback contract are missing.|check|
|NativeConditionAuthor|`nativeCondition.issue.registryDependency`|未接入原 RPG registry 的作者投影。|The original RPG author registry projection is required.|check|
|NativeConditionAuthor|`nativeCondition.discardMessage`|当前条件编辑器中尚未保存的修改将丢弃；已保存到原项目草稿的内容会保留。|Uncommitted edits in this condition editor will be discarded. Changes already saved to the original project draft are retained.||
|NativeConditionAuthor|`nativeCondition.readOriginalProject`|重新读取原项目|Read the original project again||
|NativeConditionAuthor|`nativeCondition.customEventOnly`|仅限原个人节点或检定结果，在同一动作内执行冻结的 CUSTOM 属性规则。无载荷、外部收件人或定时触发；暂不支持共享主体。|Original personal node or check outcome only. Executes the frozen CUSTOM rules in this action; no event payload, external recipient or timer. Shared owners are not supported.||
|NativeStoryWalkingAuthor|`walkingAuthor.legacy.scope`|原 v1 只含节点/地区与授权时长，不含入口。查看不会改写旧 hash/旧局；只有明确升级、保存并经原审核后才使用新声明。|Version 1 contains only nodes, regions and authorization duration, without entrances. Viewing preserves the original content and existing sessions. A new declaration is used only after explicit upgrade, save and the original review.|check|
|NativeStoryWalkingAuthor|`walkingAuthor.saveScope`|不在此保存服务器、申请新权限或启用定位。仍需原保存/审核/发布及原导航许可；旧局不会补入新入口。入口变更或撤审使旧导航来源不可确认时，只能显式回读，不自动绕路或完成任务。|This page does not save to the server, request permissions or enable location. The original save, review, publication and navigation authorization still apply. New entrances are not added to existing sessions. If an entrance changes or review is withdrawn, the original source must be read again explicitly; no automatic rerouting or task completion occurs.|check|
|OpsSafety|`opsSafety.incident.redemptionFrozen`|该核销暂时冻结，等待复核。|This redemption is on hold for review.|check|
|PayoutReceiver|`payoutAccount.state.FROZEN`|已冻结|Frozen|check|
|PersonalLocationShare|`personalLocationShare.refreshReceived`|刷新接收快照|Refresh||
|PersonalLocationShare|`personalLocationShare.confirmationSummary`|接收成员 %@，模式 %@，最多 %@ 秒；政策 %@ v%@。确认窗口与采集共用此时长上限，等待会缩短可用时间。设备最新位置会上传服务端；接收方仅看到所选精度投影，原点按获批策略暂存。仅前台共享，已看见的信息无法收回。系统降低精度时不能按 EXACT 共享。若权限窗口使应用离开前台，返回后须重新核验与确认，不会自动恢复。|Recipient %@, mode %@, up to %@ seconds; policy %@ v%@. Confirmation and capture share this time limit, so waiting reduces the remaining time. The latest device location is uploaded to the server. The recipient sees only the selected precision projection; the original point is retained temporarily under the approved policy. Sharing is foreground-only, and information already seen cannot be recalled. Reduced system accuracy cannot be shared as EXACT. If the permission prompt takes the app out of the foreground, recheck and confirm after returning; sharing will not resume automatically.||
|PersonalLocationShare|`personalLocationShare.status.27`|该政策要求接收者接受，但接受流程尚未接通，已禁止共享。|The recipient needs to accept first, and that isn't available yet. Sharing is off.||
|PersonalLocationShare|`personalLocationShare.read.loaded`|上次读取快照，并非实时状态。|As of the last check; may not be live.||
|PlayCreatorTail|`audit.note.readFailed`|结果读取失败，保留原号和冻结输入，请重试读取。|The result could not be read. The original number and text are kept; try reading again.||
|PlayCreatorTail|`audit.note.unconfirmed`|原申诉结果未确认，保留原号和冻结输入；查无不代表未提交。|The original appeal result is not confirmed. The original number and text are kept; not found does not mean not submitted.||
|PlayRecovery|`pack.status.RUN_SNAPSHOT`|本局冻结内容|Locked for this run|check|
|PlayTaskOutcome|`detail.unknown`|此前操作可能已到达服务端。核对进度只读取记录，不会重新提交。|The earlier action may have reached the service. Checking progress only reads the record and does not resend it.|check|
|ProfileCurrentReview|`profile.currentReview.liveWhenRead`|本次读取时，服务端报告该次提交仍在展示。|That avatar is still showing on your profile.|check|
|ProfileCurrentReview|`profile.currentReview.notLiveWhenRead`|本次读取时，服务端报告该次提交未在展示。|That avatar isn’t showing on your profile.|check|
|ProjectCloudDraftReceipt|`processing.savedFact`|原项目写入已确认。以下审核与媒体记录关联本次请求，不代表项目已获批准或上线。|Your project is saved. The review and media checks below are for this submission; they don't mean it's approved or published.||
|ProjectCloudDraftReceipt|`processing.unavailable`|后续处理记录暂不可用，已确认的原项目写入事实仍保留。|Review status isn't available right now. Your project is still saved.||
|ProjectDraftStoryPreview|`projectDraftStoryPreview.mediaScope`|图片和音频在此以占位显示。|Images and audio appear as placeholders here.|check|
|ProjectDraftStoryPreview|`projectDraftStoryPreview.reason.branchRoute`|此处尚未接通分支路线预览。原有分支数据保留，不会推断一条路线。|Branch-route preview is not connected here. Existing branch data is preserved; this screen will not invent a route.|check|
|ProjectDraftStoryPreview|`projectDraftStoryPreview.kind.image`|图片占位|Image placeholder|check|
|ProjectDraftStoryPreview|`projectDraftStoryPreview.kind.audio`|音频占位|Audio placeholder|check|
|ProjectNodeRouteMapping|`projectRouteMapping.reason.unsupported`|只读：此图或配置超出支持的现有路线格式或大小。|Read-only: this graph or configuration is outside the supported existing-route format or size.|check|
|ProjectNodeRouteMapping|`projectRouteMapping.reason.outcomes`|只读：无法从当前匹配的玩法模板快照验证已声明的结果。|Read-only: declared outcomes cannot be verified from the current, matching gameplay template snapshot.|check|
|ProjectNodeRouteMapping|`projectRouteMapping.reason.fallback`|不可用：分支和带现实门禁的目标需要通往无门禁节点的有效回退路线。|Unavailable: branching and gated destinations need a valid fallback to an ungated node.|check|
|ProjectOriginalRecovery|`projectOriginal.committed`|原保存已确认。审核、发布与媒体处理仍分别确认。|The original save was confirmed. Review, publication, and media processing are separate.|check|
|RoamPassportHistory|`roam.serverHistory.summary`|服务端护照统计|Passport totals|check|
|RoamPassportHistory|`roam.serverHistory.localBoundary`|仅显示本机已有补充，不上传、不读取相册、不加入服务端统计。|Only shows what's already on this device. Nothing is uploaded, your photo library isn't opened, and these aren't added to your totals.|check|
|RoamPassportHistory|`roam.serverHistory.trackBoundary`|轨迹仅作示意，不代表到场或结算凭据。服务端保留期到期后可无轨迹。|The route sketch is for reference only. It doesn't prove you were there. Older routes may no longer be kept.|check|
|RoamReceivedStamp|`roam.receivedMetadata.total`|服务端邮票总数|Stamps received|check|
|RpgConditionAuthor|`rpgCondition.copy.001`|请按原合同明确配置；未写回。|Set the values explicitly according to the original contract. Nothing has been written back.||
|RpgConditionAuthor|`rpgCondition.copy.004`|原保存器已保存完整本地草稿，尚未保存服务器或发布。|The original save flow saved the complete local draft. Nothing has been saved to the server or published.||
|RpgConditionAuthor|`rpgCondition.copy.005`|原项目或配置已变化，未覆盖。|The original project or configuration changed. Nothing was overwritten.||
|RpgConditionAuthor|`rpgCondition.copy.015`|只写入原 schema2 的状态启用值与正式容量5，仍需原项目保存、请求恢复和发布。模板状态效果编辑尚未接入；本页不改变玩家状态或重置旧局。|Writes only the original schema2 condition switch and capacity 5. Continue through the original project save, request recovery and publication. Template condition-effect editing is not connected. This page does not change player conditions or reset existing runs.||
|RpgEnvironmentAuthor|`rpgEnvironment.copy.001`|请按原合同明确配置；未写回。|Set the values explicitly according to the original contract. Nothing has been written back.||
|RpgEnvironmentAuthor|`rpgEnvironment.copy.004`|原保存器已保存完整本地草稿，尚未保存服务器或发布。|The original save flow saved the complete local draft. Nothing has been saved to the server or published.||
|RpgEnvironmentAuthor|`rpgEnvironment.copy.005`|原项目或配置已变化，未覆盖。|The original project or configuration changed. Nothing was overwritten.||
|RpgEnvironmentAuthor|`rpgEnvironment.copy.014`|本页只声明原三个开关；模板天气与室内配置编辑尚未接入，不提供实时观测或定位授权。仍需原项目保存与发布。|This page declares only the original three switches. Template weather and indoor configuration editing aren't connected. It provides neither live observations nor location authorization. The original project still needs to be saved and published.||
|RpgResourceAuthor|`rpgResource.copy.016`|留空即不声明士气保底，不会采用默认恢复量。仅明确启用士气的发布版本在原章节阶段休整时执行；不新增休息按钮，不改变旧局冻结规则。|Leave blank to omit a morale floor; no default recovery amount is used. Only published versions with morale explicitly enabled apply this floor during the original chapter stage rest. This adds no rest button and does not change existing runs’ frozen rules.||
|RpgResourceAuthor|`rpgResource.copy.020`|确认写回并保存原项目草稿|Confirm and save the local draft||
|RpgResourceAuthor|`rpgResource.copy.022`|已沿原保存器保存本地草稿，尚未保存服务器或发布。|The local draft was saved through the original save flow. Nothing has been saved to the server or published.||
|RpgResourceAuthor|`rpgResource.copy.023`|沿原项目保存／同请求恢复／发布及真实新局初始化。旧局不补资源、不迁移余额；原消费、技能点、专长及TEAM写端均不改；阶段士气保底只由原STAGE_REST写端使用明确冻结值。|Continue through the original project save, same-request recovery, publication and new-run initialization. Existing runs receive no resource refill or balance migration. Spending, skill points, talents and TEAM writes stay unchanged. Only the original STAGE_REST writer uses the explicitly frozen morale floor.||
|RpgResourceAuthor|`rpgResource.issue.28`|hp含原资源合同之外字段；不会删除它们。|Health contains fields outside the original resource contract. They won't be deleted.||
|RpgResourceAuthor|`rpgResource.issue.37`|morale含原资源合同之外字段；不会删除它们。|Morale contains fields outside the original resource contract. They will not be deleted.||
|RpgResourceAuthor|`rpgResource.issue.44`|luck含原资源合同之外字段；不会删除它们。|Luck contains fields outside the original resource contract. They will not be deleted.||
|RpgResourceAuthor|`rpgResource.issue.51`|inspiration含原资源合同之外字段；不会删除它们。|Inspiration contains fields outside the original resource contract. They will not be deleted.||
|UsageConsentEvidence|`usageEvidence.boundary`|只读查看本账号的应用启动用途记录。留痕不代表当前授权，不授权 AI、照片、位置或其他用途处理。|A read-only history of the consent choices this account made when opening the app. A past record isn't your current permission and doesn't allow AI, photo, location or any other use.|check|
|UsageConsentEvidence|`usageEvidence.empty`|本账号暂无应用启动用途的服务端记录。本地选择不等于服务端回执。|No consent records for this account yet. Choices saved only on this device don't appear here.|check|
|UsageConsentEvidence|`usageEvidence.original`|原请求留痕|Record details|check|
|UsageConsentEvidence|`usageEvidence.latest`|这是此原始文档类型最新的留痕事件，并非当前权限判定。|Your most recent record for this document. It isn't a current permission decision.|check|
|UsageConsentEvidence|`usageEvidence.nativeBindingUnavailable`|尚无已批准的原生应用及市场绑定。所示为原记录类型及版本当前留存的来源，不证明当时展示的正文。此处不提供接受或撤回，也不删除既有留痕。|The text shown is the version currently stored for this document, which may differ from what you saw at the time. You can't accept or withdraw consent here, and nothing is deleted.|check|
|UsageConsentEvidence|`usageEvidence.event.AGREE`|留痕事件：同意|Recorded event: agreed|check|
|UsageConsentEvidence|`usageEvidence.event.REVOKE`|留痕事件：撤回|Recorded event: revoked|check|
|UsageConsentEvidence|`usageEvidence.error.missing`|本账号此用途下未找到该原请求记录。|No record with this ID for your account.|check|
|WalkingValidation|`walkingValidation.ttl`|授权时长须为1至300秒的整数，不接受前导零或空白。|Authority duration must be an integer from 1 to 300 seconds, without leading zeros or whitespace.|check|
|WalkingValidation|`walkingValidation.originalContract`|原草稿、配置版本或整体大小未通过原保存检查，请核对；未写入修改。|The original draft, configuration version or total size failed the original save check. Review it; no changes were written.|check|
|WalletIncomeAnalysis|`wallet.analysis.slice`|本次已读到分页末尾；这些分页仍不是原子快照，也不证明账户完整收入。|The end of this page sequence was reached. These pages are not an atomic snapshot or proof of complete account income.|check|
|WalletIncomeAnalysisRead|`wallet.analysis.read.scope`|仅通过原收入明细接口读取最多 10 页、每页 20 条。按北京时间月份汇总已收到的记录；不读取余额来补齐、不创建账本快照或授予提现权限。|Covers up to your latest 2,000 income records, grouped by month (Beijing time). It doesn't change your balance or start a withdrawal.|check|
|WalletIncomeAnalysisRead|`wallet.analysis.read.changed`|分页顺序、总数或内容校验发生变化；停止继续读取，不按完整快照汇总。|Your records changed while loading, so loading stopped. The summary may be incomplete.|check|
|WorkshopCommerce|`workshopCommerce.purchaseBoundary`|购买不等于发布或开局。版本与授权范围保持冻结。|Purchase doesn't publish content or start a run. Your purchased version and license scope remain frozen.|check|
|WorkshopCommerce|`workshopCommerce.serverOrder`|服务端订单|Server order|check|
|WorkshopCommerce|`workshopCommerce.ownedLicenses`|我的持久授权|My persistent licenses|check|
|WorkshopCommerce|`workshopCommerce.confirmationQuestion`|确认当前价目、固定版本和条款？|Confirm this price, pinned version and frozen terms?|check|
|WorkshopCommerce|`workshopCommerce.error.transactionRecoveryPending`|服务端授权已核实，Apple 交易完成确认仍待恢复。请先查回原订单，再发起其他购买。|The server license is confirmed. Apple transaction acknowledgment is still pending; recover the original order before starting another purchase.|check|
|WorkshopCommerce|`workshopCommerce.viewOriginalLicense`|查看原授权快照|View original license|check|
|WorkshopCommerce|`workshopCommerce.originalLicenseBoundary`|此快照显示本人取得时的版本与原条款，不使用当前目录报价。之后改价不会改写此记录。|This receipt shows your acquired version and original terms, not the current catalog offer. A later price change does not change this receipt.|check|
|WorkshopCommerce|`workshopCommerce.originalLicense`|原授权快照|Original license snapshot|check|
|WorkshopCommerce|`workshopCommerce.statusReason`|服务端状态说明|Status explanation from the service|check|
|WorkshopCommerce|`workshopCommerce.statusReasonUnavailable`|服务端未提供状态原因，不能据此推断原因或认定正在进行的玩法已取消。|The service has not provided a status explanation. Do not assume the reason or that an ongoing run has been canceled.|check|
|WorkshopCommerce|`workshopCommerce.library.title`|我的持久许可证|My durable licenses||
|WorkshopCommerce|`workshopCommerce.library.boundary`|许可、包、版本与权利以原冻结记录为准。查看不会购买、恢复支付或自动安装；旧许可不自动覆盖新版。|Licenses, packages, versions and rights follow the original frozen records. Viewing does not purchase, recover payment or install automatically. An older license does not cover a newer version.|check|
|WorkshopOwned|`workshopOwned.validUntil`|领取时冻结的免费授权期限（UTC）|Frozen free-license deadline (UTC)|check|
|WorkshopOwned|`workshopOwned.purchasesUnavailable`|此处暂不提供已购买玩法包的记录。所购版本可持久使用，不因订阅到期失效；具体范围及合法撤权仍按冻结条款处理。|Purchased-package records are not available here yet. Purchased versions retain durable use without subscription renewal; specific scope and lawful withdrawal still follow their frozen terms.|check|
|WorkshopOwned|`workshopOwned.package.open`|查看版本与冻结条款|View version and frozen terms||
|WorkshopOwned|`workshopOwned.package.loading`|正在读取冻结信息…|Loading frozen metadata…||
|WorkshopOwned|`workshopOwned.package.version`|冻结版本名称|Frozen version label|check|
|WorkshopOwned|`workshopOwned.package.termsVersion`|冻结条款版本|Frozen terms version|check|
|WorkshopOwned|`workshopOwned.package.termsHash`|冻结条款 SHA-256|Frozen terms SHA-256|check|
|WorkshopOwned|`workshopOwned.package.validUntil`|免费授权冻结期限（UTC）|Frozen free-license deadline (UTC)|check|
|WorkshopOwned|`workshopOwned.package.snapshot`|不可变来源信息|Immutable attribution|check|
|WorkshopOwned|`workshopOwned.package.commercialUse`|冻结的商用条款|Frozen commercial-use term|check|
|WorkshopOwned|`workshopOwned.package.adaptation`|冻结的改编条款|Frozen adaptation term|check|
|WorkshopOwned|`workshopOwned.package.translation`|冻结的翻译条款|Frozen translation term|check|
|WorkshopOwned|`workshopOwned.package.redistributionProhibited`|冻结的再分发条款：禁止。|Frozen redistribution term: prohibited.|check|
|WorkshopOwned|`workshopOwned.package.frozenRights`|原冻结许可政策|Original frozen policy|check|
|WorkshopOwned|`workshopOwned.package.regions`|冻结条款中的明确地域|Explicit regions in frozen terms|check|
|WorkshopOwned|`workshopOwned.package.limitNotice`|这里展示授权记录中冻结的明确限额，不代表剩余容量，也不直接授予安装、商用或游戏准入权限。|These are the frozen authorization-record limits. They do not show remaining capacity or grant installation, commercial use or game admission.|check|
|WorkshopOwned|`workshopOwned.package.limits`|冻结的使用范围限制|Frozen scope limits|check|
|WorkshopOwned|`workshopOwned.package.policy.ALLOWED`|原冻结条款允许|Allowed by the frozen term|check|
|WorkshopOwned|`workshopOwned.package.policy.PROHIBITED`|原冻结条款禁止|Prohibited by the frozen term|check|
|WorkshopPaidInstall|`workshopPaidInstall.targetHash`|目标内容校验值|Target payload hash|check|
|WorkshopPaidInstall|`workshopPaidInstall.version`|所购冻结版本|Frozen purchased version|check|
|WorkshopPaidInstall|`workshopPaidInstall.sourceHash`|源版本校验值|Source content hash|check|
|WorkshopPaidInstall|`workshopPaidInstall.commercialYes`|商业用途：是，仍以冻结条款为准|Commercial use: yes, subject to frozen terms|check|
|WorkshopPaidInstall|`workshopPaidInstall.state.EXPIRED`|本次安装预留已到期，不代表长期授权到期。|This installation hold expired; it does not expire the durable license.|check|
|WorkshopPaidInstall|`workshopPaidInstall.termsHash`|冻结条款校验值|Frozen terms hash|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.sourceHash`|原文摘要|Original content hash|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.frozenTerms`|冻结授权条款|Frozen license terms|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.termsHash`|条款摘要|Terms hash|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.termsDocumentHash`|原始条款资料摘要|Original terms document hash|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.perpetualVersion`|长期使用权对应冻结的所购版本，与AI订阅额度分开；后续退款或撤销仍按许可状态处理。|Durable use applies to the frozen purchased version, separately from AI subscription allowances. Refunds or revocation still follow the license status.|check|
|WorkshopPaidInstalledText|`workshopPaidInstalledText.adaptationNotGranted`|冻结条款不授予内容修改权限。|Frozen terms do not grant content editing.|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.draftHash`|当前草稿校验值|Current draft hash|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.version`|所购冻结版本|Purchased frozen version|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.sourceHash`|原文校验值|Source hash|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.termsVersion`|冻结条款版本|Frozen terms version|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.termsHash`|冻结条款校验值|Frozen terms hash|check|
|WorkshopPaidProfessional|`workshopPaidProfessional.templateHash`|创建时草稿校验值|Draft hash at creation|check|
|WorkshopPurchased|`workshopPurchased.perpetual`|持久使用所购版本|Durable use of the purchased version|check|
|WorkshopPurchased|`workshopPurchased.contentHash`|冻结内容哈希|Frozen content hash|check|
|WorkshopPurchased|`workshopPurchased.durationScope`|所购版本不会随 AI 订阅到期而失效，仍受冻结范围约束；暂停或合法撤权可能限制使用，不自动包含著作权、转售权或未来全部版本。|The purchased version does not expire with an AI subscription. Its frozen scope still applies; suspension or lawful revocation can restrict use. Copyright, resale and all future versions are not included automatically.|check|
|WorkshopPurchased|`workshopPurchased.termsVersion`|冻结条款版本|Frozen terms version|check|
|WorkshopPurchased|`workshopPurchased.termsHash`|冻结条款哈希|Frozen terms hash|check|
|WorkshopPurchased|`workshopPurchased.frozenTerms`|冻结许可条款|Frozen license terms|check|
|WorkshopPurchased|`workshopPurchased.explicitUnlimited`|冻结条款明确不限数量|Explicitly unlimited in the frozen terms|check|
|WorkshopPurchased|`workshopPurchased.policy.ALLOWED`|冻结条款允许|Allowed by the frozen terms|check|
|WorkshopPurchased|`workshopPurchased.policy.PROHIBITED`|冻结条款禁止|Prohibited by the frozen terms|check|
|WorkshopUpgradePresentation|`manifest.h5.body`|当前阶段仅支持标准 qmod (questify.mod) 模组包；questify.h5 仍处于设计阶段，客户端不提供 WebView 容器且拒绝加载。|Only standard qmod (questify.mod) packages are supported. questify.h5 remains in design; the app has no WebView container and will not load these packages.||
|WorkshopUpgradePresentation|`manifest.authority.body`|manifest.json 不得声明受保护字段：%@。|manifest.json must not declare this protected field: %@.||
|WorkshopUpgradePresentation|`manifest.invalid.body`|请检查 manifest.json 的包名、语义化版本号、入口文件、依赖哈希及文件列表完整性。|Check the package name, semantic version, entry file, dependency hashes and complete file list in manifest.json.||
|ZeroHPAuthor|`zeroHP.copy.004`|当前项目不可完整编辑，请返回原项目读取权限与版本。|Full editing is unavailable. Return to the project to reload access and version.||
|ZeroHPAuthor|`zeroHP.copy.012`|先编辑副本，完成后沿原保存器持久保存整份本地草稿；本地保存失败会保留副本。退出或返回放弃未确认副本，之后仍须在原项目保存服务器草稿／发布。|Edit a working copy. Done saves the full local draft through the existing saver; a failed local save retains the copy. Leaving discards unconfirmed edits. You still need to save or publish from the original project.||
|ZeroHPAuthor|`zeroHP.copy.020`|旧版 BLOCK_PAID／LEGACY_END／旧挑战、原生端未支持的步数恢复及未知版本原样保留；退出与完成都不改写原配置。|Legacy BLOCK_PAID, LEGACY_END, old challenges, unsupported step recovery, and unknown versions are preserved. Neither Cancel nor Done rewrites them.||
|ZeroHPAuthor|`zeroHP.copy.024`|微信运动证明未在原生端开放；本机步数不是等价证明，不能启用或修改此恢复项。|WeRun proof is unavailable in the native app. Device steps are not equivalent proof. This recovery option cannot be enabled or edited.||
|ZeroHPAuthor|`zeroHP.copy.048`|原规则以归零后第一次同步的微信运动步数为起点。原生端不以本地传感器替代；此选项不可启用。|The original rule starts from the first WeRun sync after reaching zero. Native sensors cannot replace it; this option cannot be enabled.||
|ZeroHPAuthor|`zeroHP.copy.081`|微信运动步数恢复未在原生端开放；不能使用本机步数代替证明。已有配置保留，需改为支持的策略后才能完成修改。|WeRun step recovery is unavailable in the native app. Device steps cannot replace its proof. Existing settings are preserved; select a supported policy to finish editing.||
|ZeroHPAuthor|`zeroHP.hpExtra`|hp含原资源合同之外字段；不会删除它们。|HP contains fields outside the original resource contract. They won't be deleted.||
