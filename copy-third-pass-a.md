| Catalogue | Key | zh now | en now | Use |
|---|---|---|---|---|
|Localizable|`coupon.safety.frozen.fail`|冻结券回读保护：FROZEN 锁定或防重放回读未启用|Frozen coupon protection: FROZEN lock or replay-safe readback off|check|
|Localizable|`coupon.safety.frozen.ok`|冻结券回读保护：FROZEN 锁定与防重放回读已启用|Frozen coupon protection: FROZEN lock and replay-safe readback on|check|
|Localizable|`coupon.safety.journey.fail`|w2-05 卡券运行态：只读回读或核销状态核验未就绪|w2-05 coupon runtime: read-only readback or redeem status check not ready|check|
|Localizable|`coupon.safety.journey.ok`|w2-05 卡券运行态：只读回读与核销状态核验已就绪|w2-05 coupon runtime: read-only readback and redeem status check ready|check|
|Localizable|`coupon.safety.row.capabilities.summary`|未审阅的赞助奖池申领与核销写接口默认全部关闭，不触发任何网络写请求|Unreviewed sponsored pool claim and redeem writes stay off by default and never send a network write|check|
|Localizable|`coupon.safety.row.frozen.evidence`|FROZEN 状态禁止重复提交 · 仅提供重新回读|No resubmits while FROZEN · readback only|check|
|Localizable|`coupon.safety.row.frozen.summary`|处于 FROZEN 或网络结果未知的券码立即锁定操作按钮，仅允许服务端只读刷新核对|Coupons that are FROZEN or have an unknown network result lock their actions at once; only a read-only server refresh is allowed|check|
|Localizable|`coupon.safety.row.frozen.title`|冻结券与未知结果回读保护|Frozen and unknown-result coupon protection|check|
|Localizable|`coupon.safety.row.journey.summary`|卡券列表、详情、核销码展示与状态回读严格遵循服务端事实，不伪造本地核销成功|Coupon lists, details, redeem codes and status readback follow the server exactly; no local redemption is ever faked|check|
|Localizable|`coupon.safety.row.journey.title`|w2-05 卡券运行态只读核验链路|w2-05 coupon runtime read-only check|check|
|Localizable|`account.featuresPending`|已登录，其余原生业务页面仍在迁移中。|You're signed in. The remaining native business screens are still being migrated.|check|
|Localizable|`activity.registrationPending`|报名和支付仍在迁移中，当前页面尚不能创建订单。|Registration and payment are still being migrated. No order can be created here yet.||
|Localizable|`approvedRelease.checkFailed`|无法核实当前已审核快照。审核可能仍在等待、已变更，或内容暂不支持、服务不可用。本次查询未创建或重试发布版本；已保存的请求继续保留。|We couldn't confirm the approved version. Review may still be in progress, the content may have changed, or the service is unavailable. Nothing was published, and your saved request is kept.||
|Localizable|`Base UI 测试分片与 gitleaks 门禁修复闭环`|Base UI 测试分片与 gitleaks 门禁修复闭环|Base UI test sharding and gitleaks gate repair loop||
|Localizable|`chapterReplacement.unknown %@`|已发送请求但未取得确切结果（%@）。请勿重复发送，只能按完整目标回读核实。|The invite was sent, but we couldn’t confirm the result (%@). Don’t send it again; check its status instead.|check|
|Localizable|`chapterReplacement.verified.application %lld`|补位邀请已回读确认（状态 PENDING，申请 %lld）。|Replacement invite sent and waiting for a reply (application %lld).|check|
|Localizable|`chapterStory.imageGated`|插图媒体服务尚未接通|Illustrations are awaiting media access||
|Localizable|`characterCard.definition.legacy`|历史角色未保存建卡快照，当前按主题最新规则展示。|This older character has no creation snapshot; shown with the theme's latest rules.|check|
|Localizable|`characterCard.definition.recorded`|仅展示服务端已记录的本人角色数值。|Showing only your character values recorded on the server.|check|
|Localizable|`city.read.frozen`|已冻结|Frozen||
|Localizable|`citySnapshot.expired`|地图快照已过期|This map is out of date||
|Localizable|`cloud06.actionBudget.complete`|原请求已完成|The original request is complete|check|
|Localizable|`cloud06.actionBudget.notRun`|原请求未获执行，请刷新后查看状态。|The original request did not run. Refresh to see the status.|check|
|Localizable|`cloud06.actionBudget.original`|原请求|Original request|check|
|Localizable|`cloud06.actionBudget.pending`|结果待确认。不会再次提交原请求。|The result is still unconfirmed. The original request won't be submitted again.|check|
|Localizable|`cloud06.actionBudget.unauthorized`|尚未取得本次原请求授权。|This original request is not authorized yet.|check|
|Localizable|`cloud06.actionBudget.unavailableDetail`|保留原请求，不会自动重新提交。|The original request is kept and will not be submitted again.|check|
|Localizable|`club.enroll.refundUnavailable`|当前原生版本暂不提供退款操作。|Refund actions are unavailable in this native build.|check|
|Localizable|`club.fixtureNotice`|离线俱乐部示例 · 未连接后端|Offline club sample • no backend connection||
|Localizable|`club.gov.action.submitEvidence`|提交证据哈希|Submit evidence hash|check|
|Localizable|`club.gov.field.evidenceHash`|64位SHA-256证据哈希|64-character SHA-256 evidence hash|check|
|Localizable|`club.gov.storyProjection`|此处展示公开章节与玩法，答案通过独立权限校验接口获取|This is the public chapter and gameplay projection. Answers use a separate permission-checked request|check|
|Localizable|`club.refund.policy`|报名取消、现金到账与积分返还是不同结果。资格与退款按购买时冻结的政策执行。|Canceling, the cash refund and returned points are tracked separately. Refunds follow the policy shown when you bought.|check|
|Localizable|`club.topic.genericOps.action.AUTHORITY_RESUME`|恢复在线权威|Resume online authority||
|Localizable|`club.topic.genericOps.action.LOCATION_REBIND`|迁移到批准备用站|Move to approved backup stop||
|Localizable|`Content is unconfirmed: reading may be unapproved, rights may have changed, the profile may not be native text, or the read may be unavailable. This does not mean the original installation failed.`|内容尚未确认：可能未获批准读取、权益可能已变化、资料可能不是原生文本，或读取暂不可用。这并不表示原安装失败。|Content is unconfirmed: reading may be unapproved, rights may have changed, the profile may not be native text, or the read may be unavailable. This does not mean the original installation failed.|check|
|Localizable|`cooperation.contact`|服务端提供的联系方式|Contact details supplied by the service|check|
|Localizable|`coopflow.field.termsFrozen`|条款已锁定|Terms frozen|check|
|Localizable|`coopflow.station.frozenOnAccept %@`|%@ · 接受后冻结|%@ · frozen on accept|check|
|Localizable|`coopflow.station.frozenOnAcceptUnnamed`|接受后冻结|Frozen on accept||
|Localizable|`coopflow.station.hint`|每条邀约明确选择一个据点；商家接受后冻结，订单间不能重复使用。|Each invitation names one station. It is frozen once the merchant accepts and cannot be reused across orders.||
|Localizable|`couponManagement.acknowledged`|服务端已确认操作，请检查刷新后的列表|The server acknowledged the action. Check the refreshed list.|check|
|Localizable|`couponManagement.claimUnavailable`|暂不支持领取：源接口尚未定义领取操作。已领券仍可在券包中查看|Claiming is unavailable: the source contract does not define a claim operation. Claimed coupons remain in your coupon wallet.|check|
|Localizable|`creatorRoot.firstMatch`|开局时按顺序检查规则，仅应用第一条命中规则，并冻结本局配置。|Rules are checked in order at session start. Only the first match applies, and the resulting session configuration is frozen.|check|
|Localizable|`creatorStudio.metric.clientObserved`|客户端观测，非最终结果|Client-observed events (not final)||
|Localizable|`creatorStudio.outcome.entry`|复报 · 分析适配入口|Re-registration · analytics||
|Localizable|`cyBiz.seat.claimed`|已占位|Taken||
|Localizable|`discovery.topicPreviewHint`|此预览展示模板库中的信息。当前原生版本暂不支持复制到草稿或配置章节。|This preview shows the library listing. Copying a route into your drafts and configuring its chapters are not available in this native build yet.|check|
|Localizable|`externalGame.index.notice %@ %@`|仅 HTML / JavaScript，不下载原生代码。桥接 %1$@ 只开放 %2$@。收费为 NONE。仍在待审核的提交会在服务器审核窗口后升级（默认 3 天，原因 REVIEW_TIMEOUT）。已从已通过目录下架的游戏会在下次启动时从本机删除。举报保持未处理，直到服务器标为已解决。|HTML and JavaScript only. No native code is downloaded. Bridge %1$@ allows only %2$@. Monetization is NONE. A submission still pending is escalated after the server review window (default 3 days, reason REVIEW_TIMEOUT). A game that leaves the approved catalog is removed from this device on the next launch. A report stays open until the server marks it resolved.|check|
|Localizable|`freeBundle.status.HELD`|冻结中|Frozen|check|
|Localizable|`h5.answersRejected`|不接受客户端提供的答案。|Answers supplied by the client are not accepted.||
|Localizable|`h5.hashMismatch`|内容哈希不一致。|The content hash does not match.||
|Localizable|`h5.progressStored`|进度已保存在本设备，不作为权威结果。|Progress is saved on this device only and may not count yet.||
|Localizable|`h5.rejectAnswers`|拒绝客户端提供的答案|Reject client-supplied answers||
|Localizable|`hash 仅关联原冻结版本，不是客户端核准签名或当前使用许可。`|hash 仅关联原冻结版本，不是客户端核准签名或当前使用许可。|The hash only relates to the original frozen version; it is not a client-approved signature or a current usage license.|check|
|Localizable|`Licensed frozen source`|已授权的冻结来源|Licensed frozen source|check|
|Localizable|`mapPublicLayers.withheldCount`|因缺少权威版本/状态而保留未渲染的条目数|Withheld incomplete items|check|
|Localizable|`media.poster.phase.completed`|服务端已确认本次打卡|The server confirmed this check-in|check|
|Localizable|`media.stamp.exactRetry`|再次确认仅使用原照片与原幂等键核对。结果确认前请勿重新上传或重拍。|Confirmation reuses the same uploaded photo and request key. Do not upload or retake while the result is unresolved.|check|
|Localizable|`memberTemplate.mediaUnavailable`|玩法图片服务尚未接通|Template images are awaiting media access|check|
|Localizable|`merchant.aftercareProgress.evidence.recorded`|服务端已记录凭证；此页面暂不支持图片预览。|Evidence recorded by the server. Image preview is unavailable on this screen.|check|
|Localizable|`merchant.assist.error.unknown`|请求结果未知，请勿重复提交，可能已消耗服务额度。草稿未被修改。|The request outcome is unknown. Do not repeat it; it may have used provider quota. Your draft was not changed.|check|
|Localizable|`merchant.business.frozenReview`|冻结确认内容|Frozen confirmation|check|
|Localizable|`merchant.business.localDraft`|表单先保存在本页，预览确认前不会提交。|This form is local until a frozen review is explicitly confirmed.||
|Localizable|`merchant.content.field.phone`|服务端提供的电话|Phone supplied by server|check|
|Localizable|`merchant.content.xpUnavailable`|探索值暂不可编辑：保留的源记录表明后端会校验，但不会保存。|Exploration-value editing is unavailable: the retained source says the backend validates it without persisting it.|check|
|Localizable|`merchant.engagement.frozenReview`|冻结操作预览|Frozen action review||
|Localizable|`merchant.engagement.localDraft`|本地草稿。生成冻结预览前会检查受众和权限。|Local draft. Audience and permissions are checked before a frozen review.|check|
|Localizable|`merchant.operations.addExampleImage`|添加示例图片占位|Add example image placeholder|check|
|Localizable|`merchant.operations.confirmExampleBody`|是否仅将这份草稿保存到本次会话的离线示例？|Save this frozen draft only to the offline example for this session?|check|
|Localizable|`merchant.operations.decorPreserved`|行业、精选内容、服务信息及位置字段按读取值保留；相关选择器需要独立验证的契约。|Category, featured content, service details and location fields remain as read. Their selectors need separate verified contracts.|check|
|Localizable|`merchant.operations.localDraftOnly`|修改仅保留在内存中，不会提交或持久保存。|Your edits stay in memory and are not submitted or persisted.|check|
|Localizable|`merchant.operations.syntheticArtwork`|示例占位图|Example placeholder image||
|Localizable|`merchant.operatorRole.permission.crm.export.detail`|按照服务端权限和审计规则申请导出客户记录。|Request customer exports under the server’s access and audit rules.|check|
|Localizable|`merchant.operatorRole.permission.crm.sensitive.read.detail`|读取服务端允许查看的客户敏感字段。获取联系方式可能还需单独同意和校验。|Read sensitive customer fields allowed by the server. Contact access may require separate consent and checks.|check|
|Localizable|`merchant.operatorRole.permission.operator.manage.detail`|在服务端同时确认团队管理资格时，管理员工邀请和岗位。|Manage staff invitations and roles when the server also confirms team-management access.|check|
|Localizable|`merchant.operatorRole.scope`|这里只显示服务端为所选岗位返回的权限。每次操作仍由服务端校验门店归属和当前权限。|Only permissions returned for the selected role are listed. The server still checks store ownership and current access for each action.|check|
|Localizable|`merchant.preparation.omissionHint`|留空时请求不发送该字段，不会清除已有服务端值。保存沿用既有模板权限与回读流程。|An empty value is omitted from the request and does not clear an existing server value. Saving uses the existing template permissions and readback flow.|check|
|Localizable|`merchant.templateBrowser.loadedCount %lld`|已加载 %1$lld 个玩法，服务端总数未知|%1$lld templates loaded; server total unavailable|check|
|Localizable|`merchantCoop.aiNpc.intro.avatar.title`|它是你的店在城瘾里的分身|Your shop's stand-in in Chein||
|Localizable|`merchantMarketing.iOSCheckoutUnavailable`|iOS 暂不支持数字权益自助购买，尚未提供 Apple 内购接口|Digital-entitlement checkout is unavailable on iOS. No Apple purchase integration has been supplied.|check|
|Localizable|`merchantNPC.recordingUnavailable`|录音不可用，需确认服务器可用性并接入获准的录音服务。|Recording unavailable. Server availability and an approved capture provider are required.||
|Localizable|`modUpgrade.r3.change.compositionRights`|组合授权或其原审核凭证变化（详见前后冻结条款）|Combination license or its review record changed (compare the old and new terms)||
|Localizable|`modUpgrade.r3.compareNote`|请逐项比较前后授权。未列入的主体、地点、翻译或改编权不能推定拥有；版本选择不会扩大原许可，旧稿和旧场次不会自动迁移。|Compare the old and new rights line by line. Anything not listed — people, places, translation or adaptation — isn't included. Choosing a version never widens your license, and old drafts and sessions don't move over automatically.||
|Localizable|`modUpgrade.r3.comparisonHash`|比较 hash|Comparison hash||
|Localizable|`modUpgrade.r3.comparisonUnknown`|完整条款比较暂不可用。旧记录没有这些详情，不代表权益相同或全权；不能据此确认新的升级。已有的请求仍可查看。|The full terms comparison isn't available: an older response or saved record has no details. That doesn't mean the rights are the same or unlimited, so a new upgrade can't be confirmed from it. An existing request can still be viewed read-only.||
|Localizable|`modUpgrade.r3.contentHash`|内容 hash|Content hash||
|Localizable|`modUpgrade.r3.draftHash`|原稿 hash|Draft hash||
|Localizable|`modUpgrade.r3.hashNote`|hash 仅关联原冻结版本，不是客户端核准签名或当前使用许可。|This hash only links to the original frozen version. It isn't an approval signature or a license to use.||
|Localizable|`modUpgrade.r3.installationLimit`|冻结安装限额（非当前剩余额度）|Install limit at purchase (not what's left now)||
|Localizable|`modUpgrade.r3.noCompositionRights`|该份冻结条款未包含组合授权；不默认授予主体/地点、翻译、改编、remix 或嵌入式再分发权。|These terms include no combination license, so people/places, translation, adaptation, remix and embedded redistribution aren't granted by default.||
|Localizable|`modUpgrade.r3.permission.allowed`|仅冻结范围内允许|Allowed within the frozen scope only||
|Localizable|`modUpgrade.r3.release`|授权 release|Licensed release||
|Localizable|`modUpgrade.r3.rightsContentHash`|授权内容 hash|Licensed content hash||
|Localizable|`modUpgrade.r3.rightsHash`|组合授权 hash|Combination license hash||
|Localizable|`modUpgrade.r3.sourceHash`|来源 hash|Source hash||
|Localizable|`modUpgrade.r3.sourceTerms`|原已购冻结条款|Terms you bought (frozen)||
|Localizable|`modUpgrade.r3.targetTermsOwned`|目标已购冻结条款|New version terms you own (frozen)||
|Localizable|`modUpgrade.r3.termsHash`|条款 hash|Terms hash||
|Localizable|`mp.rank.unattributed %lld`|%lld 局缺少冻结地理，未计入||check|
|Localizable|`mp.vb.attribution.currencyNote`|归因金额按订单实付的人民币快照，不与活动币种换算。|Attribution amounts use CNY order snapshots.|check|
|Localizable|`mpd.postGov.type.READ_ONLY`|账号只读|Account read-only|check|
|Localizable|`nativeCondition.customEventOnly`|仅限原个人节点或检定结果，在同一动作内执行冻结的 CUSTOM 属性规则。无载荷、外部收件人或定时触发；暂不支持共享主体。|Original personal node or check outcome only. Executes the frozen CUSTOM rules in this action; no event payload, external recipient or timer. Shared owners are not supported.||
|Localizable|`nativeCondition.readOnly`|保留原语法供查看；编辑需要兼容的作者合同。|The original syntax is preserved for review. Editing requires a compatible author contract.||
|Localizable|`nativeEnrollment.review.create`|为此账户与应用创建持久的 Apple App Attest 密钥，然后从活动服务获取挑战并准备 Apple 证明。向活动服务发送证明前会再次供你审核。|Create a persistent Apple App Attest key for this account and app, then obtain a challenge from the activity service and prepare an Apple attestation. You will review before sending the attestation to the service.|check|
|Localizable|`nativePlatform.issue.invalidContract`|服务返回了不兼容的原生数据。|The service returned incompatible native data.|check|
|Localizable|`official.rewardConditions`|奖励按活动服务端规则执行，本页不代表已发放。|Rewards follow the event’s rules. This page doesn’t mean a reward has been given.|check|
|Localizable|`orderLifecycle.explanation.refundPolicy`|请查看服务端最新退款规则及截止时间。|Check the latest refund policy and deadline.|check|
|Localizable|`orderLifecycle.pass.serverAuthority`|所有权、权益及有效期须由服务端验证。本地状态或附近位置不能证明核销资格。|The owner, uses and expiry are checked when the ticket is scanned. Its status here or being nearby isn't enough to redeem it.|check|
|Localizable|`orderLifecycle.pass.verificationHint`|出码与核销是两个独立的服务端操作，此预览不会执行。|This preview doesn't create a code or redeem the ticket.|check|
|Localizable|`orderLifecycle.payment.failed`|服务端显示支付未完成或订单已关闭|Payment not completed, or the order is closed|check|
|Localizable|`orderLifecycle.payment.paid`|服务端显示支付已完成|Payment completed|check|
|Localizable|`orderLifecycle.timeline.refunded`|服务端显示退款已完成|Refund completed|check|
|Localizable|`orderLifecycle.verification.reportedRedeemed`|示例服务端回执显示已核销|Sample server response reports redemption|check|
|Localizable|`ownerDraft.unsupported.title`|暂不支持编辑草稿内容|Payload editing unavailable||
|Localizable|`parityB.shared.epoch %lld`|权威 %lld|Authority %lld|check|
|Localizable|`play.answer.advancedRequired`|此任务有高级玩法前置要求，需先接入对应的权威会话流程才能提交。|This task needs a game mode that isn't available yet, so answers can't be submitted.||
|Localizable|`play.answer.mediaUnavailable`|此题含有原生模块暂不支持展示的媒体，完整题目可展示后才能提交。|This question includes media that this native module can't present yet. Submission is unavailable until the complete question can be shown.||
|Localizable|`playerEvidence.review.detail`|确认向当前任务版本提交此凭证？任务完成状态以服务端为准。|Submit this evidence for the current task? The task is completed once it’s checked.|check|
|Localizable|`playerGap.signup.cancel`|撤销原请求|Cancel signup|check|
|Localizable|`playerGap.signup.retry`|按原请求重试|Try again|check|
|Localizable|`playkit.photo.frameGuide`|取景参考。原生相机内的轮廓叠加仍待验收。|Framing reference. The native camera framing overlay still requires acceptance.|check|
|Localizable|`playkit.scan.overlayGate`|显形与 AR 回复需要已验收的原生渲染器，当前不展示替代结果。|Overlay and AR replies need an approved native renderer. No substitute result is shown.|check|
|Localizable|`playkit.type.terminal.sense`|感官接口 ............ ok|Sensor interface ............ ok||
|Localizable|`playkitLegacy.window.providerGate`|源提醒依赖微信订阅授权，尚未批准等效的原生权限或订阅链路。|The source reminder uses WeChat subscription authorization. No equivalent native permission or subscription has been approved.|check|
|Localizable|`playkitSpatial.error.markerCalibrationRequired`|原生图像追踪开始前，需要提供并验收识别图的实际宽度|The reference image needs an accepted physical-width calibration before native tracking can start|check|
|Localizable|`playkitSpatial.error.unvalidatedScan`|请先由服务端验证扫码结果|Your scan needs to be verified first.|check|
|Localizable|`playx.advanced.draw`|请求服务端抽取|Draw from the server|check|
|Localizable|`playx.advanced.turnsNotice`|角色和轮次以服务端为准，本地交互不能代替其他成员完成|Roles and turns are set for the whole team. You can't take another member's turn.|check|
|Localizable|`playx.phase.needsReadback`|等待服务端回读|Checking the result…|check|
|Localizable|`playx.phase.rejected`|服务端已拒绝|Not accepted|check|
|Localizable|`playx.phase.retryable`|可重试原请求|You can try again|check|
|Localizable|`profile.currentReview.liveWhenRead`|本次读取时，服务端报告该次提交仍在展示。|The server reported that submission as displayed when checked.|check|
|Localizable|`profile.currentReview.notLiveWhenRead`|本次读取时，服务端报告该次提交未在展示。|The server reported that submission as not displayed when checked.|check|
|Localizable|`projectEdit.preflightFailed`|最终检查或提交凭据保存失败，没有发起新提交。|The final check or durable intent save failed. No new submission was started.||
|Localizable|`publisher.host.unavailable`|暂时无法核实发布者权限，请刷新详情。|Publisher authority is unavailable. Refresh the source details.||
|Localizable|`qmodImport.detail.unexpectedEntry %@`|%@ 不在 manifest.json 的文件列表中。|%@ isn't listed in manifest.json.|check|
|Localizable|`qmodImport.intro`|提交前检查 .qmod 玩法包，不会上传或运行。|Check a .qmod package before you submit it. Nothing is uploaded or run.||
|Localizable|`Read original request result`|读取原请求结果|Read original request result|check|
|Localizable|`Read the same original request`|读取同一原请求|Read the same original request|check|
|Localizable|`Read-only original paid MOD allocation facts. Amounts are not buyer gross payments, wallet balances, paid-out funds or available withdrawals. No payable amount, tax or reserve is calculated.`|仅供查看的原付费 MOD 分配记录。金额不是买家实付总额、钱包余额、已打款金额或可提现金额，也不计算应付金额、税费或备付金。|Read-only original paid MOD allocation facts. Amounts are not buyer gross payments, wallet balances, paid-out funds or available withdrawals. No payable amount, tax or reserve is calculated.|check|
|Localizable|`Readback is temporarily unavailable. Retain the original outcome without resending creation.`|暂时无法回读。请保留原结果，不要重新提交创建。|Readback is temporarily unavailable. Retain the original outcome without resending creation.|check|
|Localizable|`Refund/chargeback amounts are only totals confirmed by the original writer. Zero or an unset dispute flag does not prove there is no provider dispute. This view never queries a provider or converts UNKNOWN to zero.`|退款/拒付金额仅为原写入方确认的合计。零或未设置争议标记并不能证明不存在渠道争议。此页面不会查询渠道，也不会把“未知”当作零。|Refund/chargeback amounts are only totals confirmed by the original writer. Zero or an unset dispute flag does not prove there is no provider dispute. This view never queries a provider or converts UNKNOWN to zero.|check|
|Localizable|`registration.pending`|原生注册接口尚未接通，当前操作没有创建账号。|Native registration is not connected yet. No account has been created.|check|
|Localizable|`rewards.pledge.freeze`|申请冻结|Ask to freeze||
|Localizable|`rewards.validity.ELAPSED`|有效期已结束，奖励账状态可能仍待服务端处理|Validity window elapsed; the award record may await server processing|check|
|Localizable|`roam.experience.settled`|已核对服务端结算|Server settlement confirmed|check|
|Localizable|`roam.experience.voucherHint`|签发核销码属于服务端操作。本页不会将示例码、二维码图片或自动续期展示为可用凭证|An issued code is a server action. No sample code, QR image or automatic renewal is presented as a usable voucher.|check|
|Localizable|`shopNPCQuestionReuse.transcriptUnavailable`|未返回原问题的识别文字，不能将占位说明当作问题更正或重新生成。可以手动输入新的问题。|Your spoken words weren't returned, so this question can't be edited or asked again. You can type a new question.||
|Localizable|`team.mode.provisional`|加入方式修改合同尚待核验，暂不可更改|Changing the join method is unavailable until the source contract is verified|check|
|Localizable|`templateAuthor.preference.error.budget`|检查未完成：配置超过本地大小、深度、预览或运算预算。原文已保留，这不表示服务端判定其无效。|Check incomplete: this configuration exceeds the local size, depth, preview or work budget. The original text is retained; it has not been declared invalid by the server.|check|
|Localizable|`templateAuthor.preference.error.combinations`|普通选项组合超过 4096，请按服务端规则拆分题组。|More than 4096 ordinary combinations: split the questionnaire as required by the server contract.|check|
|Localizable|`templateAuthor.preference.previewScope`|这是作者配置预览。保留选择依据占位符，不执行答题、发放奖励或共享标签。|Author configuration only. Choices placeholders are retained; this does not play the questionnaire, issue rewards or share tags.|check|
|Localizable|`templateMedia.audioUnavailable`|此处暂不可使用原生音频文件选择。检查结果不是可播放音频，也不是已添加附件。|Native audio document selection is unavailable here. Inspection is not playable audio or an attachment.||
|Localizable|`templateMedia.imageUnavailable`|此版本暂不可使用原生图片选择。|Native image selection is unavailable in this build.||
|Localizable|`The original options or history exceeded the safe read capacity and are incomplete. No absence of pending requests is assumed and no new installation is enabled. Original requests and receipts are retained.`|原选项或历史记录超出安全读取容量，内容不完整。不会假定不存在待处理请求，也不会开放新的安装。原请求和回执均会保留。|The original options or history exceeded the safe read capacity and are incomplete. No absence of pending requests is assumed and no new installation is enabled. Original requests and receipts are retained.|check|
|Localizable|`This is the original request's server receipt, not permission to submit in the latest state below. Exhausted attempts do not mean a correct answer.`|这是原请求的服务器回执，并不代表可以按下方最新状态提交。尝试次数用尽并不表示答案正确。|This is the original request's server receipt, not permission to submit in the latest state below. Exhausted attempts do not mean a correct answer.|check|
|Localizable|`ticketWallet.redemption.notImplemented`|App 内暂不支持入场码|Redemption codes aren't available in this native version yet|check|
|Localizable|`UNKNOWN 不是失败。离页、重启后仍核对同一请求；不换 ID、不重发，也不把当前选定或库存当作原请求成功。`|UNKNOWN 不是失败。离页、重启后仍核对同一请求；不换 ID、不重发，也不把当前选定或库存当作原请求成功。|UNKNOWN isn't a failure. After leaving the page or restarting, the same request is still checked; the ID isn't changed, nothing is resent, and the current selection or inventory isn't treated as proof the original request succeeded.|check|
|Localizable|`verificationCode.phase.unavailable`|此票或据点码暂不可用，请查看最新服务端记录。|This pass or voucher is unavailable. Check the latest server record.|check|
|Localizable|`WGS-84 / GCJ-02 Isolated (Once-Only Projection)`|WGS-84 / GCJ-02 已隔离（仅投影一次）|WGS-84 / GCJ-02 Isolated (Once-Only Projection)|check|
|Localizable|`workshopCommerce.r2.composition.grantHash %@`|授权摘要：%@|Grant hash: %@|check|
|Localizable|`workshopCommerce.r2.composition.note`|以上只是购买时冻结的合同范围，不包括原始素材转售或下载、未来大版本、额外安装次数或场地同意。未列出的不授权；撤权和安全检查仍会进行。|This is only the contract scope frozen at purchase. It doesn't include reselling or downloading the original assets, future major versions, extra installs or venue consent. Anything not listed isn't granted; revocations and safety checks still apply.||
|Localizable|`workshopCommerce.r2.composition.profile %@`|合同：%@|Contract: %@|check|
|Localizable|`workshopCommerce.r2.permission.adaptation.allowed`|改编：合同范围内允许|Adaptation: allowed within the contract|check|
|Localizable|`workshopCommerce.r2.permission.commercial.allowed`|商业使用：合同范围内允许|Commercial use: allowed within the contract|check|
|Localizable|`workshopCommerce.r2.permission.embedded.allowed`|在已批准组合中嵌入分发：合同范围内允许|Embedding in approved combinations: allowed within the contract|check|
|Localizable|`workshopCommerce.r2.permission.remix.allowed`|Remix：合同范围内允许|Remix: allowed within the contract|check|
|Localizable|`workshopCommerce.r2.permission.translation.allowed`|翻译：合同范围内允许|Translation: allowed within the contract|check|
|Localizable|`world.environment.waitingSource`|环境事实仍在等待已签名的服务端来源。不使用本地天气。|Environment facts are waiting on a signed server source. Local weather is not used.|check|
|Localizable|`world.equipment.waitingSource`|装备为 WAITING_SOURCE。客户端不编造背包。|Equipment is WAITING_SOURCE. Inventory is not invented on the client.|check|
|Localizable|`world.expiry.waitingSource`|在服务端给出 asOf 与 expiresAt 之前，期限为 WAITING_SOURCE。设备时钟不能证明窗口仍有效。|Expiry is WAITING_SOURCE until the server supplies asOf and expiresAt. The device clock cannot prove the window is still valid.|check|
|Localizable|`world.party.waitingSource`|队伍名册为 WAITING_SOURCE。空列表不是成功的队伍。|Party roster is WAITING_SOURCE. An empty list is not a successful party.|check|
|Localizable|`Your original native text/choice snapshot only—not the current edited draft, or permission to save, export, publish or play. qmod, composed topics and H5 keep their existing entries.`|仅为你原生文本/选项的原始快照，不是当前编辑中的草稿，也不代表可以保存、导出、发布或游玩。qmod、组合主题和 H5 保持原有入口。|Your original native text/choice snapshot only—not the current edited draft, or permission to save, export, publish or play. qmod, composed topics and H5 keep their existing entries.|check|
|Localizable|`不删除原供给/服务端回执，不恢复申请、供给或批准；UNKNOWN 不可清除。`|不删除原供给/服务端回执，不恢复申请、供给或批准；UNKNOWN 不可清除。|The original offer and server receipt are not deleted, and the application, offer or approval is not restored; UNKNOWN cannot be cleared.|check|
|Localizable|`不可变核对 · 明确退出一次`|不可变核对 · 明确退出一次|Immutable review · withdraw explicitly once||
|Localizable|`以上只表示原冻结合同范围，不授予原始资产转售/下载、未来所有大版本、额外安装额度或当前地点同意。缺省项不扩权；当前撤权及安全条件仍由原服务检查。`|以上只表示原冻结合同范围，不授予原始资产转售/下载、未来所有大版本、额外安装额度或当前地点同意。缺省项不扩权；当前撤权及安全条件仍由原服务检查。|The above only describes the original frozen contract scope; it does not grant resale/download of original assets, all future major versions, extra install quota or current venue consent. Defaults never expand rights; current revocation and safety conditions are still checked by the original service.|check|
|Localizable|`作者草稿读回、结局兼容、版本快照与创作者中心 (OPT-030..033)`|作者草稿读回、结局兼容、版本快照与创作者中心 (OPT-030..033)|Author draft read-back, ending compatibility, version snapshots and creator center (OPT-030..033)||
|Localizable|`使用原项目保存／同请求恢复／发布后冻结。不会给既有局补开始、到达或线索；TEAM、非当前节点、过目不忘规则仍不因此开放。`|使用原项目保存／同请求恢复／发布后冻结。不会给既有局补开始、到达或线索；TEAM、非当前节点、过目不忘规则仍不因此开放。|Uses the original project's save / same-request recovery / freeze after publishing. Existing games do not get retroactive start, arrival or clue grants; TEAM, non-current-node and photographic-memory rules are still not opened by this.||
|Localizable|`保留原请求，不会自动重新提交。`|保留原请求，不会自动重新提交。|Your action is saved and won't be sent again automatically.|check|
|Localizable|`俱乐部会费合同、64期排期候补、带队位置共享与置顶广播 (OPT-050..053)`|俱乐部会费合同、64期排期候补、带队位置共享与置顶广播 (OPT-050..053)|Club dues contract, 64-occurrence scheduling waitlist, leader location sharing and pinned broadcast (OPT-050..053)||
|Localizable|`先由原保存器确认完整本地草稿保存成功，再关闭此副本；本地失败保留编辑。仍须使用页面原云保存／发布，服务器按本版本角色与属性定义校验并冻结。`|先由原保存器确认完整本地草稿保存成功，再关闭此副本；本地失败保留编辑。仍须使用页面原云保存／发布，服务器按本版本角色与属性定义校验并冻结。|The original saver first confirms the full local draft saved successfully, then this copy closes; on a local failure your edits are kept. You must still use the page's original cloud save/publish, and the server validates and freezes against this version's character and attribute definitions.||
|Localizable|`共享回执表单合同、迁移回退门禁与关键链追踪 (OPT-070..072)`|共享结果表单、迁移回退检查与关键链路追踪 (OPT-070..072)|Shared result form, migration rollback check and key-path tracing (OPT-070..072)||
|Localizable|`再次回读`|再次回读|Read back again|check|
|Localizable|`冻结原因及原影响，核对退出`|冻结原因及原影响，核对退出|Freeze reason and original impact, review withdrawal||
|Localizable|`冻结核对后的原供给/影响已变化，此请求未调用原退出 writer。`|冻结核对后的原供给/影响已变化，此请求未调用原退出 writer。|The original offer/impact changed after the frozen review; this request did not call the original withdrawal writer.||
|Localizable|`原 PLAYER 写能力／command 端点未批准或已撤销，当前只读。`|原 PLAYER 写能力／command 端点未批准或已撤销，当前只读。|The original PLAYER write capability / command endpoint is not approved or has been revoked; read-only for now.|check|
|Localizable|`原冻结组合授权范围`|原冻结组合授权范围|Original frozen combined-authorization scope|check|
|Localizable|`原因不满足原长度/内容一致性；防护处理后的文本与冻结原因不一致也会拒绝，不静默修改或截断。此请求未调用原退出 writer。`|原因不满足原长度/内容一致性；防护处理后的文本与冻结原因不一致也会拒绝，不静默修改或截断。此请求未调用原退出 writer。|The reason does not meet the original length/content consistency rules; text that differs from the frozen reason after sanitizing is also rejected and never silently altered or truncated. This request did not call the original withdrawal writer.||
|Localizable|`原已购冻结条款`|原已购冻结条款|Originally purchased frozen terms|check|
|Localizable|`原投票结果 · 只读`|原投票结果 · 只读|Original poll result · read-only|check|
|Localizable|`原授权范围无法按当前合同解释；不能忽略限制后继续领取或购买。`|原授权范围无法按当前合同解释；不能忽略限制后继续领取或购买。|The original license scope can't be interpreted under the current contract; you can't ignore the restriction and continue to claim or buy.|check|
|Localizable|`原本机比较仅说明当时确认的冻结条款；不把它当成当前有效权益或服务端成功结果。`|原本机比较仅说明当时确认的冻结条款；不把它当成当前有效权益或服务端成功结果。|The original on-device comparison only describes the frozen terms confirmed at that time; it is not treated as currently valid entitlement or a server-side success.|check|
|Localizable|`原请求字段详情`|原请求字段详情|Original request field details|check|
|Localizable|`原请求结果尚未确认。请查询原结果，不要重复提交。`|原请求结果尚未确认。请查询原结果，不要重复提交。|We haven't confirmed your sign-up yet. Check its status instead of sending it again.|check|
|Localizable|`原项目、会话或草稿已变化，须关闭重开；旧副本不能写回。`|原项目、会话或草稿已变化，须关闭重开；旧副本不能写回。|The original project, session or draft changed; close and reopen. The old copy cannot be written back.||
|Localizable|`原项目已变化，请重新读取；不会覆盖其他编辑。`|原项目已变化，请重新读取；不会覆盖其他编辑。|The original project changed; please read it again. Other edits will not be overwritten.||
|Localizable|`只读原请求的预览 / 当前草稿`|只读原请求的预览 / 当前草稿|Read-only preview / current draft of the original request|check|
|Localizable|`同一原请求 · 安装前冻结预览`|同一原请求 · 安装前冻结预览|Same original request · frozen pre-install preview|check|
|Localizable|`同一原请求 · 当前安装稿读回`|同一原请求 · 当前安装稿读回|Same original request · current installed draft read-back|check|
|Localizable|`城市地图快照`|城市地图快照|City map||
|Localizable|`完整冻结条款比较 UNKNOWN。旧响应或旧 journal 没有这些详情，不代表权益相同或全权；不能据此确认新的升级。已存在的原请求仍可只读恢复。`|完整冻结条款比较 UNKNOWN。旧响应或旧 journal 没有这些详情，不代表权益相同或全权；不能据此确认新的升级。已存在的原请求仍可只读恢复。|The full frozen-terms comparison is UNKNOWN. An old response or journal lacks these details, which does not mean identical or full rights; a new upgrade cannot be confirmed on this basis. An existing original request can still be recovered read-only.|check|
|Localizable|`客户端不能自行批准`|客户端不能自行批准|The client can't approve this on its own|check|
|Localizable|`尚未取得本次原请求授权。`|尚未取得本次原请求授权。|This action isn't allowed yet.|check|
|Localizable|`已阅，只清本机原请求身份`|已阅，只清本机原请求身份|Acknowledged; clear only this device's original request identity|check|
|Localizable|`当前结构 / graph 配置（只读原字节）`|当前结构 / graph 配置（只读原字节）|Current structure / graph configuration (original bytes, read-only)|check|
|Localizable|`当前草稿暂不可编辑。请返回原编辑器处理登录、权限或原保存结果后重试。`|当前草稿暂不可编辑。请返回原编辑器处理登录、权限或原保存结果后重试。|The current draft can't be edited right now. Return to the original editor to handle sign-in, permissions or the original save result, then try again.||
|Localizable|`持久许可证与版本可用性分别记录。ACTIVE 不是可运行批准；安装、原运行、内容与地区仍需原服务当前检查。`|持久许可证与版本可用性分别记录。ACTIVE 不是可运行批准；安装、原运行、内容与地区仍需原服务当前检查。|The persistent license and version availability are recorded separately. ACTIVE is not approval to run; installation, original running, content and region still need current checks by the original service.|check|
|Localizable|`本机无可读取的原升级选择；不是服务端从未升级的证明。可在目标许可的原安装历史查本人已装结果。`|本机无可读取的原升级选择；不是服务端从未升级的证明。可在目标许可的原安装历史查本人已装结果。|No readable original upgrade selection exists on this device; this is not proof the server never upgraded. You can check your installed results in the target license's original install history.|check|
|Localizable|`本次原项目读取基线：%lld种恢复`|本次原项目读取基线：%lld种恢复|Loaded project baseline: %lld recoveries||
|Localizable|`权威回读 %@`|权威回读 %@|Authoritative readback %@|check|
|Localizable|`正在查询原请求`|正在查询原请求|Checking your sign-up…|check|
|Localizable|`沿原项目保存／同请求恢复／发布及真实新局初始化。旧局不补资源、不迁移余额；原消费、技能点、专长及TEAM写端均不改；阶段士气保底只由原STAGE_REST写端使用明确冻结值。角色页另读本人原局当前资源，检定结果展示该原请求已保存余额。`|保存、重新提交、发布和新开一局都沿用此项目的设置。已开始的局不会补发资源，也不会迁移余额；已消耗的资源、技能点、专长和队伍数据不变；阶段士气保底只在阶段休整时使用固定值。角色页显示本人当前局的资源，检定结果显示提交时保存的余额。|Saving, submitting again, publishing and starting a new game all follow this project’s settings. Games already started get no extra resources and no balance transfer; spent resources, skill points, specialties and team data stay unchanged; the stage morale floor uses a fixed value only during a stage rest. The character page shows your current game’s resources, and check results show the balance saved when you submitted.||
|Localizable|`生成的是目标版本的新私有稿；不据此替换旧稿、旧 release 或旧 run，也不执行版本降级。`|生成的是目标版本的新私有稿；不据此替换旧稿、旧 release 或旧 run，也不执行版本降级。|A new private draft of the target version is generated; it does not replace the old draft, release or run, and no version downgrade is performed.|check|
|Localizable|`结果待确认。不会再次提交原请求。`|结果待确认。不会再次提交原请求。|Waiting for the result. Your action won't be sent again.|check|
|Localizable|`该份冻结条款未包含组合授权；不默认授予主体/地点、翻译、改编、remix 或嵌入式再分发权。`|该份冻结条款未包含组合授权；不默认授予主体/地点、翻译、改编、remix 或嵌入式再分发权。|This frozen terms document includes no combined authorization; subject/venue, translation, adaptation, remix or embedded redistribution rights are not granted by default.|check|
|Localizable|`请逐项比较前后授权。未列入的主体、地点、翻译或改编权不能推定拥有；版本选择不会扩大原许可，旧稿和旧场次不会自动迁移。`|请逐项比较前后授权。未列入的主体、地点、翻译或改编权不能推定拥有；版本选择不会扩大原许可，旧稿和旧场次不会自动迁移。|Compare the before and after authorizations item by item. Subjects, venues, translation or adaptation rights not listed cannot be presumed; choosing a version does not widen the original license, and old drafts and sessions are not migrated automatically.|check|
|Localizable|`返回并回读原方案`|返回并回读原方案|Go back and re-read the original plan|check|
|Localizable|`这是原草稿读取服务返回的当前配置，可能已被作者编辑；不是原冻结内容、当前许可、审核发布或运行结果的替代证明。`|这是原草稿读取服务返回的当前配置，可能已被作者编辑；不是原冻结内容、当前许可、审核发布或运行结果的替代证明。|This is the current configuration returned by the original draft-read service and may have been edited by the author; it is not a substitute for the original frozen content, current license, review/publishing or run results.|check|
|Localizable|`这是原请求未完成安装的结果，不是卸载旧稿、回退旧 release/run、退款或客户端退还额度的证明。`|这是原请求未完成安装的结果，不是卸载旧稿、回退旧 release/run、退款或客户端退还额度的证明。|This is the result of an original request that didn't complete installation; it is not proof of uninstalling the old draft, rolling back the old release/run, a refund, or a client-side quota return.|check|
|Localizable|`这里只读原账。处理中、UNKNOWN 和未读到结果不是退款成功；不会查询渠道或创建/执行退款。`|这里只读原账。处理中、UNKNOWN 和未读到结果不是退款成功；不会查询渠道或创建/执行退款。|This is the original ledger, read-only. Processing, UNKNOWN and unread results are not a successful refund; no channel query is made and no refund is created or executed.|check|
|Localizable|`退款记录、会话到期或安装预留到期都不自动等于全部持久许可作废；这里不扩展更新版本或使用期限。`|退款记录、会话到期或安装预留到期都不自动等于全部持久许可作废；这里不扩展更新版本或使用期限。|A refund record, session expiry or install-reservation expiry does not automatically void the entire persistent license; this page does not extend update versions or the usage period.|check|
|Localizable|`随后使用原项目保存、同请求结果恢复及发布。保存后的原项目重载显示读取基线；新共享局按发布快照提供恢复方式，旧局和已保存动作不被追改。`|随后使用原项目保存、同请求结果恢复及发布。保存后的原项目重载显示读取基线；新共享局按发布快照提供恢复方式，旧局和已保存动作不被追改。|Then use the original project's save, same-request result recovery and publish. After saving, the reloaded original project shows the read baseline; new shared games offer recovery methods per the published snapshot, and old games and saved actions are not retroactively changed.||
|Localizable|`需要现存 schema2 RPG 规则；缺失、旧版或非原字符串配置保留，不用空模板替换。`|需要项目现有的 RPG 规则（schema 2）；缺失、旧版或非文本的配置会原样保留，不会用空模板替换。|This needs the project's existing RPG rules (schema 2). Missing, older or non-text settings are kept as they are and never replaced with an empty template.||
|Localizable|`须已有原 schema2 规则；不覆盖缺失、旧版或未识别配置。`|需要项目现有的规则（schema 2）；不会覆盖缺失、旧版或无法识别的配置。|This needs the project's existing rules (schema 2). Missing, older or unrecognized settings are never overwritten.||
|Localizable|`templateExternalGame.stubPlay.badge`|示例试玩（本地占位）|Sample round (local stand-in)||
|Localizable|`cityLesson.streak.freezes`|冻结卡|Freezes||
