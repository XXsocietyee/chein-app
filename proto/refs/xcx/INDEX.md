# xcx screenshots

One row per file. `__sim` was rendered with `setData` and did not call the write.

| File | Route | State | How reached | Prototype page |
| --- | --- | --- | --- | --- |
| `roam__map__event__sim.jpg` | `pages/roam/index` | event-overlay | setData eventOverlay from _buildEventOverlay. 验证到达 not tapped. | roam-session |
| `roam__map__footprint__sim.jpg` | `pages/roam/index` | footprint | setData footprintHint.show | roam-session |
| `roam__map__idle__sim.jpg` | `pages/roam/index` | idle | setData roamIdle true, screen still map | roam-session |
| `roam__map__nearby__sim.jpg` | `pages/roam/index` | nearby-banner | setData nearbyBanner.show and one nearbyPois row. Arrow not tapped. | roam-session |
| `roam__map__pace-sources__sim.jpg` | `pages/roam/index` | pace-sources | setData paceCard.sourcesOpen true | roam-session |
| `roam__map__pace__sim.jpg` | `pages/roam/index` | pace-card | setData paceCard from _paceCardFor fields. 确认到点 not tapped. | roam-session |
| `roam__map__prompt__sim.jpg` | `pages/roam/index` | roam-prompt | setData roamPrompt.show | roam-session |
| `roam__map__sim.jpg` | `pages/roam/index` | map | setData screen map, paused true. goStart not called. | roam-session |
| `roam__map__slow__sim.jpg` | `pages/roam/index` | map-slow | setData mapLoad slow | roam-session |
| `roam__map__visit__sim.jpg` | `pages/roam/index` | visit | setData visit.active with poi.name. Check-in not tapped. | roam-session |
| `roam__passport.jpg` | `pages/roam/index` | passport | evaluate switchIntroTab key=passport, waited for _loadIntroPassport | roam-passport |
| `roam__passport__error__sim.jpg` | `pages/roam/index` | passport-error | setData passportError true | roam-passport |
| `roam__passport__loading__sim.jpg` | `pages/roam/index` | passport-loading | setData passportLoading true | roam-passport |
| `roam__passport__scroll1.jpg` | `pages/roam/index` | passport-scroll | scroll-view .intro-passport node.scrollTo top 520 | roam-passport |
| `roam__passport__tile__sim.jpg` | `pages/roam/index` | passport-tile | setData ppOpen shaped like _ppExpand end state. Did not call onPassportTileTap (that navigates). | roam-passport |
| `roam__scene-more.jpg` | `pages/roam/index` | more | evaluate openRoamMore (read-only scene) | roam-start |
| `roam__scene-rules.jpg` | `pages/roam/index` | rules | evaluate openRoamRules (read-only scene) | roam-start |
| `roam__scene-settings.jpg` | `pages/roam/index` | settings | evaluate openRoamSettings (read-only scene) | roam-start |
| `roam__scene-tasks.jpg` | `pages/roam/index` | tasks | evaluate openRoamTasks (read-only scene) | roam-start |
| `roam__start.jpg` | `pages/roam/index` | start | switchTab pages/roam/index, introTab start, card 0, retryEntryRead | roam-start |
| `roam__start__activity-registered__sim.jpg` | `pages/roam/index` | activity-registered | setData entryActivity.registered true (发起组队). Not tapped. | roam-start |
| `roam__start__activity__sim.jpg` | `pages/roam/index` | activity-sheet | setData entrySheet activity, registered false (去报名). Not tapped. | roam-start |
| `roam__start__card-map.jpg` | `pages/roam/index` | card-map | setData introCardIdx 1 | roam-start |
| `roam__start__card-teams.jpg` | `pages/roam/index` | card-teams | setData introCardIdx 2 | roam-start |
| `roam__start__city.jpg` | `pages/roam/index` | city-strip | evaluate switchEntryStrip dataset.tab=city | roam-start |
| `roam__start__empty__sim.jpg` | `pages/roam/index` | empty | setData entryStrip [] entryLoading false | roam-start |
| `roam__start__error__sim.jpg` | `pages/roam/index` | error | setData entryLoadError true | roam-start |
| `roam__start__loading__sim.jpg` | `pages/roam/index` | loading | setData entryLoading true, entryStrip [] | roam-start |
| `roam__start__loc-error__sim.jpg` | `pages/roam/index` | loc-error | setData introError (same field goStart fail path uses) | roam-start |
| `roam__start__no-permission__sim.jpg` | `pages/roam/index` | no-permission | setData entryReadAccess denied | roam-start |
| `roam__start__peek-fold.jpg` | `pages/roam/index` | peek-folded | evaluate foldEntryPeek | roam-start |
| `roam__start__place__sim.jpg` | `pages/roam/index` | place-sheet | setData entryPlace from the on-screen city-strip item. Detail GET did not open the sheet. 导航 hidden. | roam-start |
| `roam__start__team__sim.jpg` | `pages/roam/index` | team-sheet | setData entrySheetView team. Button not tapped. | roam-start |
| `subpackageP3-badge-wall__empty__sim.jpg` | `subpackageP3/pages/badge-wall/index/index` | empty | setData loaded true badges [] | p3-badge-wall |
| `subpackageP3-badge-wall__error__sim.jpg` | `subpackageP3/pages/badge-wall/index/index` | error | setData loadFail true | p3-badge-wall |
| `subpackageP3-badge-wall__normal.jpg` | `subpackageP3/pages/badge-wall/index/index` | normal | navigateTo badge-wall | p3-badge-wall |
| `subpackageP3-badge-wall__sheet.jpg` | `subpackageP3/pages/badge-wall/index/index` | sheet | evaluate page open method for first badge. No claim/redeem. | p3-badge-wall |
| `subpackageP3-stamp-album__empty__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | empty | setData loaded true total 0 | p3-stamp-album |
| `subpackageP3-stamp-album__error__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | error | setData error true items [] | p3-stamp-album |
| `subpackageP3-stamp-album__loading__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | loading | setData loading true items [] | p3-stamp-album |
| `subpackageP3-stamp-album__no-permission__sim.jpg` | `subpackageP3/pages/stamp-album/index/index` | no-permission | setData readAccess login. Login button not tapped. | p3-stamp-album |
| `subpackageP3-stamp-album__normal.jpg` | `subpackageP3/pages/stamp-album/index/index` | normal | navigateTo stamp-album (list read) | p3-stamp-album |
| `subpackageRoam-citynode-code__loading__sim.jpg` | `subpackageRoam/citynode-code/index` | loading | setData page state ready with empty poiId so the voucher component stays on its initial loading state. issue() not called. | citynode-code |
| `subpackageRoam-citynode-code__missing.jpg` | `subpackageRoam/citynode-code/index` | missing | navigateTo citynode-code with no poiId (no issue POST) | citynode-code |
| `subpackageRoam-citystamp__cam.jpg` | `subpackageRoam/citystamp/index` | cam | navigateTo citystamp kind=sign. Camera only, no shutter submit. | city-stamp |
| `subpackageRoam-citystamp__print-empty__sim.jpg` | `subpackageRoam/citystamp/index` | print-empty | setData step print got=false | city-stamp |
| `subpackageRoam-citystamp__print__sim.jpg` | `subpackageRoam/citystamp/index` | print | setData step print got=true. exchange POST not called. | city-stamp |
| `subpackageRoam-citystamp__write__sim.jpg` | `subpackageRoam/citystamp/index` | write | setData step write. 投进信箱 not called. | city-stamp |
| `subpackageRoam-history__error__sim.jpg` | `subpackageRoam/history/index` | error | component #roamHistory setData state error | roam-history |
| `subpackageRoam-history__normal.jpg` | `subpackageRoam/history/index` | normal | navigateTo history (logged-in read) | roam-history |
| `subpackageRoam-history__scroll1.jpg` | `subpackageRoam/history/index` | scroll1 | pageScrollTo 700 | roam-history |
| `subpackageRoam-my-teams__error__sim.jpg` | `subpackageRoam/my-teams/index` | error | setData mineError true | my-teams |
| `subpackageRoam-my-teams__guest__sim.jpg` | `subpackageRoam/my-teams/index` | guest | setData guest true on mine tab | my-teams |
| `subpackageRoam-my-teams__normal.jpg` | `subpackageRoam/my-teams/index` | mine | navigateTo my-teams, tab mine. Rows not tapped. | my-teams |
| `subpackageRoam-my-teams__open.jpg` | `subpackageRoam/my-teams/index` | open | evaluate page.switchTab tab=open (loadOpen GET). Join not tapped. | my-teams |
| `subpackageRoam-nearby__error__sim.jpg` | `subpackageRoam/nearby/index` | error | setData loadError true | roam-nearby |
| `subpackageRoam-nearby__list.jpg` | `subpackageRoam/nearby/index` | list | evaluate setViewMode mode=list | roam-nearby |
| `subpackageRoam-nearby__no-permission__sim.jpg` | `subpackageRoam/nearby/index` | no-permission | setData nearbyReadAccess denied | roam-nearby |
| `subpackageRoam-nearby__normal.jpg` | `subpackageRoam/nearby/index` | map | navigateTo nearby, default map | roam-nearby |
| `subpackageRoam-nearby__range.jpg` | `subpackageRoam/nearby/index` | range-sheet | evaluate openRange | roam-nearby |
| `subpackageRoam-official-route__error__sim.jpg` | `subpackageRoam/official-route/index` | error | setData state error | official-route |
| `subpackageRoam-official-route__loading__sim.jpg` | `subpackageRoam/official-route/index` | loading | setData state loading | official-route |
| `subpackageRoam-official-route__normal.jpg` | `subpackageRoam/official-route/index` | ready | navigateTo official-route?id=1 load GET | official-route |
| `subpackageRoam-official-route__notfound__sim.jpg` | `subpackageRoam/official-route/index` | notfound | setData state notfound | official-route |
| `subpackageRoam-official-routes__empty__sim.jpg` | `subpackageRoam/official-routes/index` | empty | setData state empty | official-routes |
| `subpackageRoam-official-routes__error__sim.jpg` | `subpackageRoam/official-routes/index` | error | setData state error | official-routes |
| `subpackageRoam-official-routes__loading__sim.jpg` | `subpackageRoam/official-routes/index` | loading | setData state loading | official-routes |
| `subpackageRoam-official-routes__normal.jpg` | `subpackageRoam/official-routes/index` | normal | navigateTo official-routes, page load() GET | official-routes |
| `subpackageRoam-official-routes__scroll1.jpg` | `subpackageRoam/official-routes/index` | scroll1 | pageScrollTo 900 | official-routes |
| `subpackageRoam-poi-detail__error.jpg` | `subpackageRoam/poi-detail/index` | error | navigateTo poi-detail?poiId=sh-shanyin-road. Server rejected the seed string (id must be a Long). No numeric poi id was on the official-route nodes. | poi-detail |
| `subpackageRoam-session__notfound.jpg` | `subpackageRoam/session/index` | notfound | navigateTo session?ts=1 local miss | roam-record |
| `subpackageTools-exploration-goals__create.jpg` | `subpackageTools/exploration-goals/index` | create-form | evaluate toggleCreate. Form not submitted. | tools-goals |
| `subpackageTools-exploration-goals__error__sim.jpg` | `subpackageTools/exploration-goals/index` | error | setData error string | tools-goals |
| `subpackageTools-exploration-goals__normal.jpg` | `subpackageTools/exploration-goals/index` | normal | navigateTo exploration-goals | tools-goals |
| `subpackageTools-monthly-recap__empty__sim.jpg` | `subpackageTools/monthly-recap/index` | empty | setData items [] weeks [] counts null (empty copy branch) | tools-monthly-recap |
| `subpackageTools-monthly-recap__error__sim.jpg` | `subpackageTools/monthly-recap/index` | error | setData status error | tools-monthly-recap |
| `subpackageTools-monthly-recap__no-permission__sim.jpg` | `subpackageTools/monthly-recap/index` | no-permission | setData status no-permission | tools-monthly-recap |
| `subpackageTools-monthly-recap__normal.jpg` | `subpackageTools/monthly-recap/index` | normal | navigateTo monthly-recap | tools-monthly-recap |
| `club-apply__intro.jpg` | `pages/club/apply/index` | intro | navigateTo apply. 成为主理人 not tapped. Create redirects here because this account is not a club leader. | club-apply |
| `club-badges__empty.jpg` | `pages/club/badges/index` | empty | navigateTo badges?clubId=990005. 还没有俱乐部勋章 | club-badges |
| `club-badges__error__sim.jpg` | `pages/club/badges/index` | error | setData state error | club-badges |
| `club-badges__loading__sim.jpg` | `pages/club/badges/index` | loading | setData state loading | club-badges |
| `club-badges__missing-param__sim.jpg` | `pages/club/badges/index` | missing-param | setData state missing-param | club-badges |
| `club-checkin-detail__loading__sim.jpg` | `pages/club/checkin-detail/index` | loading | setData state loading. Skeleton titled 核销详情 | club-checkin |
| `club-checkin-detail__missing.jpg` | `pages/club/checkin-detail/index` | missing | navigateTo with no registrationId. 链接已失效 | club-checkin |
| `club-customer-detail__missing.jpg` | `pages/club/customer-detail/index` | missing | navigateTo with no memberId. No customer id was on the list. 链接已失效 | club-customer-detail |
| `club-customers__no-permission.jpg` | `pages/club/customers/index` | no-permission | navigateTo customers?clubId=990005. Access gate 「暂时不能查看」. Identical setData shells deleted. | club-customers |
| `club-detail__admin__manage__sim.jpg` | `pages/club/detail/index` | admin manage | setData viewerIsAdmin, not owner, tab manage. 发布主题 not tapped. | club-detail |
| `club-detail__loading__sim.jpg` | `pages/club/detail/index` | loading | setData detailLoaded false, welcome sheet closed | club-detail |
| `club-detail__login__sim.jpg` | `pages/club/detail/index` | login | setData loginRequired. 登录后查看俱乐部. 登录 not tapped. | club-detail |
| `club-detail__member.jpg` | `pages/club/detail/index` | member posts | detail?id=990005 (城市乐居人), closeWelcome, tab 帖文. 暂无帖文. 退出 not tapped. | club-detail |
| `club-detail__member__events.jpg` | `pages/club/detail/index` | member events | switchTab 活动. 暂时俱乐部还没有活动 | club-detail |
| `club-detail__member__overview.jpg` | `pages/club/detail/index` | member overview | switchTab 概览, welcome closed | club-detail |
| `club-detail__member__overview__scroll1.jpg` | `pages/club/detail/index` | member overview scroll | pageScrollTo 640 on overview | club-detail |
| `club-detail__notfound.jpg` | `pages/club/detail/index` | notfound | navigateTo detail?id=999999991. 俱乐部不存在. Stray 加入 float, not tapped. | club-detail |
| `club-detail__notfound__sim.jpg` | `pages/club/detail/index` | notfound | setData notFound, welcome closed. 俱乐部没能打开. 返回 not tapped. | club-detail |
| `club-detail__owner__events__sim.jpg` | `pages/club/detail/index` | owner events | setData isOwner, welcome closed, tab 活动. 发布主题 not tapped. | club-detail |
| `club-detail__owner__manage__scroll1__sim.jpg` | `pages/club/detail/index` | owner manage scroll | pageScrollTo 560. 还没有项目, 自由探索期次, 邀约 rows. 发布主题 not tapped. | club-detail |
| `club-detail__owner__manage__sim.jpg` | `pages/club/detail/index` | owner manage | setData isOwner, tab 管理. Stage card still 读取管理进度. 发布主题 not tapped. | club-detail |
| `club-detail__owner__overview__sim.jpg` | `pages/club/detail/index` | owner overview | setData isOwner, welcome closed, tab 概览. Shows 邀请成员. | club-detail |
| `club-detail__owner__settings__sim.jpg` | `pages/club/detail/index` | settings | setData settingsShow. Toggles not tapped (they POST public-visible). | club-detail |
| `club-detail__owner__sim.jpg` | `pages/club/detail/index` | owner posts | setData isOwner, welcome closed, tab 帖文. Gear visible. 退出 not tapped. | club-detail |
| `club-detail__visitor-pending__sim.jpg` | `pages/club/detail/index` | join pending | setData not joined, myJoinStatus 0. Float reads 等待主理人审核. Apply not tapped. | club-detail |
| `club-detail__visitor__sim.jpg` | `pages/club/detail/index` | visitor | setData not joined, overview. 加入 float visible, not tapped. | club-detail |
| `club-detail__welcome.jpg` | `pages/club/detail/index` | welcome | Member overview as it first opened, sheet 「欢迎加入「城市乐居人」」. 知道了 / 去看活动 not tapped. | club-detail |
| `club-edit__denied.jpg` | `pages/club/edit/index` | denied | navigateTo edit?id=990005. 暂无编辑权限. Save not tapped. | club-edit |
| `club-enroll__loading__sim.jpg` | `pages/club/enroll/index` | loading | setData permissionState loading | club-enroll |
| `club-enroll__network-error__sim.jpg` | `pages/club/enroll/index` | network-error | setData permissionState network-error. 网络连接失败 / 重新检查. Real denied auto-back sheet painted as a blank frame and was deleted. | club-enroll |
| `club-event-ops__error__sim.jpg` | `pages/club/event-ops/index` | error | setData state error | club-event-ops |
| `club-event-ops__loading__sim.jpg` | `pages/club/event-ops/index` | loading | setData state loading | club-event-ops |
| `club-event-ops__missing-param__sim.jpg` | `pages/club/event-ops/index` | missing-param | setData state missing-param | club-event-ops |
| `club-event-ops__no-permission.jpg` | `pages/club/event-ops/index` | no-permission | navigateTo event-ops?clubId=990005. 当前身份不能运营活动 | club-event-ops |
| `club-governance__appeal__ready.jpg` | `pages/club/governance/index` | appeal | navigateTo governance?appeal=1. 当前没有可申诉的封禁. Submit not tapped. | club-governance |
| `club-governance__empty__sim.jpg` | `pages/club/governance/index` | empty | setData state empty | club-governance |
| `club-governance__loading__sim.jpg` | `pages/club/governance/index` | loading | setData state loading | club-governance |
| `club-governance__missing-param__sim.jpg` | `pages/club/governance/index` | missing-param | setData state missing-param | club-governance |
| `club-governance__no-permission.jpg` | `pages/club/governance/index` | no-permission | navigateTo governance?clubId=990005. Member cannot govern. | club-governance |
| `club-governance__report__ready.jpg` | `pages/club/governance/index` | report | navigateTo governance report for the club. 填写事实并提交平台 not tapped. | club-governance |
| `club-group-code__empty__sim.jpg` | `pages/club/group-code/index` | empty | setData state empty. issue() not called. | club-group-code |
| `club-group-code__invalid.jpg` | `pages/club/group-code/index` | invalid | navigateTo with no activityId or topicId. 缺少路线或场次信息. 进入俱乐部管理 not tapped. | club-group-code |
| `club-group-code__loading__sim.jpg` | `pages/club/group-code/index` | loading | setData state loading. issue() not called. | club-group-code |
| `club-group-code__no-permission__sim.jpg` | `pages/club/group-code/index` | no-permission | setData state no-permission. issue() not called. | club-group-code |
| `club-group-code__selecting__sim.jpg` | `pages/club/group-code/index` | selecting | setData selecting with a fake option. onSelectActivity not called, so no QR was issued. | club-group-code |
| `club-join-requests__no-permission.jpg` | `pages/club/join-requests/index` | no-permission | navigateTo join-requests?clubId=990005. Same access gate as customers. Identical shells deleted. | club-join-requests |
| `club-notify__error__sim.jpg` | `pages/club/notify/index` | error | setData state error | club-notify |
| `club-notify__loading__sim.jpg` | `pages/club/notify/index` | loading | setData state loading | club-notify |
| `club-notify__missing-param__sim.jpg` | `pages/club/notify/index` | missing-param | setData state missing-param | club-notify |
| `club-notify__no-permission.jpg` | `pages/club/notify/index` | no-permission | navigateTo notify?clubId=990005. 当前身份不能发通知 | club-notify |
| `club-payout-receiver__error.jpg` | `pages/club/payout-receiver/index` | error | navigateTo payout-receiver?clubId=990005. 个人收款加载失败. 重新加载 not tapped. Bind not called. | club-payout |
| `club-payout-receiver__loading__sim.jpg` | `pages/club/payout-receiver/index` | loading | setData state loading | club-payout |
| `club-payout-receiver__missing.jpg` | `pages/club/payout-receiver/index` | missing | navigateTo with no clubId. 没有找到这个俱乐部 | club-payout |
| `club-roles__empty__sim.jpg` | `pages/club/roles/index` | empty | setData state empty. Assign not called. | club-roles |
| `club-roles__error__sim.jpg` | `pages/club/roles/index` | error | setData state error | club-roles |
| `club-roles__loading__sim.jpg` | `pages/club/roles/index` | loading | setData state loading. Skeleton titled 角色与权限 | club-roles |
| `club-roles__missing__sim.jpg` | `pages/club/roles/index` | missing | setData state missing | club-roles |
| `club-roles__no-permission.jpg` | `pages/club/roles/index` | no-permission | navigateTo roles?clubId=990005. 当前身份不能管理角色 | club-roles |
| `club-settlement__empty__sim.jpg` | `pages/club/settlement/index` | empty | setData state empty | club-settlement |
| `club-settlement__error.jpg` | `pages/club/settlement/index` | error | navigateTo settlement?clubId=990005. 结算数据暂不可用. Rows not tapped. | club-settlement |
| `club-settlement__loading__sim.jpg` | `pages/club/settlement/index` | loading | setData state loading | club-settlement |
| `club-settlement__mine__empty.jpg` | `pages/club/settlement/index` | mine empty | navigateTo settlement?mine=1. 没有本人的历史结算记录 | club-settlement |
| `club-settlement__missing-param__sim.jpg` | `pages/club/settlement/index` | missing-param | setData state missing-param | club-settlement |
| `club-topic-detail__missing.jpg` | `pages/club/topic-detail/index` | missing | navigateTo with no topic id. Member club had no topic. activityId not passed, so the director did not start. 链接已失效 | club-topic-detail |
| `club-topic-story__missing.jpg` | `pages/club/topic-story/index` | missing | navigateTo with no topic id. 链接已失效 | club-topic-story |
| `club-workbench__redirect.jpg` | `pages/club/detail/index` | redirect | workbench?id=990005 redirectTo detail overview. A member cannot stay on the manage tab. | club-workbench |
| `activity-official-inbox__empty.jpg` | `pages/activity/official-inbox/index` | empty | GET /api/official/v2/party-inbox. 暂无待处理的活动职责. Accept / decline / withdraw not tapped. | official-inbox |
| `activity-official-mine__denied.jpg` | `pages/activity/official-mine/index` | denied | GET /api/official/my-published returned 无官方发布权限. 主办控制台 and 安全恢复原投递 not tapped. | official-mine |
| `activity-official-organizer__denied__sim.jpg` | `pages/activity/official-organizer/index` | denied | setData phase denied. Opened with no id, so recovery and load() did not run. | official-organizer |
| `activity-official-organizer__error__sim.jpg` | `pages/activity/official-organizer/index` | error | setData phase error. 重试 not tapped. | official-organizer |
| `activity-official-organizer__loading__sim.jpg` | `pages/activity/official-organizer/index` | loading | setData phase loading. load() not called. | official-organizer |
| `activity-official-organizer__missing.jpg` | `pages/activity/official-organizer/index` | missing | navigateTo with no id. 链接已失效. | official-organizer |
| `playkit__index.jpg` | `pages/playkit/index/index` | index | navigateTo the package placeholder. It draws 页面不存在 and does not reLaunch. 返回 not tapped. | playkit-holder |
| `publish-activity__denied.jpg` | `pages/publish/activity/index` | denied | navigateTo with no id and no merchant scope. Role read said 发布单场活动需要俱乐部主理人身份. Submit not tapped. | publish-activity |
| `publish-activity__checking__sim.jpg` | `pages/publish/activity/index` | checking | setData accessState checking. retryAccessCheck not called. | publish-activity |
| `publish-activity__content__sim.jpg` | `pages/publish/activity/index` | content | goStep 1 on the empty form. Nothing typed. submitForm not called. | publish-activity |
| `publish-activity__form__sim.jpg` | `pages/publish/activity/index` | form | setData accessState ready, step 0. Nothing typed. submitForm not called. | publish-activity |
| `publish-activity__login__sim.jpg` | `pages/publish/activity/index` | login | setData accessState login. 去登录 not tapped. | publish-activity |
| `publish-activity__tickets__sim.jpg` | `pages/publish/activity/index` | tickets | goStep 2 on the empty form. 发布 not tapped. | publish-activity |
| `publish-fabu__map.jpg` | `pages/publish/fabu/index` | map | switchViewMode map on the blank new draft, after autosave was paused and the title was still empty. No place added. | publish-map |
| `publish-fabu__new.jpg` | `pages/publish/fabu/index` | new draft | navigateTo fabu?newDraft=1. Cloud autosave paused and disabled before the 2s timer. Title left empty. 发布 / 保存草稿 not tapped. | publish-topic |
| `publish-temp__new.jpg` | `pages/publish/temp/index` | new | navigateTo temp with no id. The 选择玩法 sheet opened on its own. Publish and draft save not tapped. | template-editor |
| `publish-template-intro__intro.jpg` | `pages/publish/template-intro/index` | intro | navigateTo template-intro. 开始创建 not tapped. | publish-template |
| `publish-template-intro__scroll1.jpg` | `pages/publish/template-intro/index` | scroll | pageScrollTo 700. 开始创建 not tapped. | publish-template |
| `subpackageA-myproject__activity.jpg` | `subpackageA/pages/myproject/index` | activity | switchTypeTab activity. 还没有活动. Create / cancel / delete not tapped. | my-projects |
| `subpackageA-myproject__ready.jpg` | `subpackageA/pages/myproject/index` | topic ready | navigateTo myproject, 主题 tab, three topics in review. Cards not opened. | my-projects |
| `subpackageA-myproject__template.jpg` | `subpackageA/pages/myproject/index` | template | switchTypeTab template. Four templates. 提交广场 / 删除 / 另存为模板 not tapped. | my-projects |
| `subpackageA-myproject__topic__scroll1.jpg` | `subpackageA/pages/myproject/index` | topic scroll | pageScrollTo 700 on the topic list. Cards not opened. | my-projects |
| `subpackageMember-coupon__denied.jpg` | `subpackageMember/coupon/coupon` | denied | POST /api/coupon/mypublishlist (list read) returned 当前身份不能查看优惠券. Stop / create / 查看我的优惠券 not tapped. | published-coupons |
| `subpackageMember-coupon__loading__sim.jpg` | `subpackageMember/coupon/coupon` | loading | setData loadState loading. Stop and create not called. | published-coupons |
| `subpackageMember-coupon-qr__loading__sim.jpg` | `subpackageMember/coupon-qr/index` | loading | setData a voucher shell with qrState loading. couponHistoryId left null. refreshToken not called. | coupon-detail |
| `subpackageMember-coupon-qr__missing.jpg` | `subpackageMember/coupon-qr/index` | missing | navigateTo with no id. 链接已失效. onShow returned before refreshToken. | coupon-detail |
| `subpackageMember-coupon-qr__notmine__sim.jpg` | `subpackageMember/coupon-qr/index` | notmine | setData entryState notmine. couponHistoryId left null. | coupon-detail |
| `subpackageMember-coupon-wallet__empty.jpg` | `subpackageMember/coupon-wallet/index` | empty | POST /api/coupon/myrecvlist. 这里还没有优惠券. openCode not called. | coupon-wallet |
| `subpackageMember-invoice__unavailable.jpg` | `subpackageMember/invoice/index` | unavailable | POST /api/invoice/list. 发票功能暂未开放. 申请开票, 撤回, and 管理抬头 not tapped. | invoice-list |
| `subpackageMember-invoice-apply__unavailable.jpg` | `subpackageMember/invoice-apply/index` | unavailable | Reads titles and eligible orders, then the feature-off shell. Submit not tapped. | invoice-apply |
| `subpackageMember-invoice-title-edit__unavailable.jpg` | `subpackageMember/invoice-title-edit/index` | unavailable | Opened with no id. 发票功能暂未开放. Nothing typed. Save not tapped. | invoice-title-edit |
| `subpackageMember-invoice-titles__unavailable.jpg` | `subpackageMember/invoice-titles/index` | unavailable | POST /api/invoice/titles. 发票功能暂未开放. Delete and edit not tapped. | invoice-titles |
| `subpackageMember-mycanyu__detail.jpg` | `subpackageMember/mycanyu/mycanyu` | detail | goOrder opens the participation sheet for an id already on the list. Cancel and 查看报名凭证 not tapped. 开始游戏 not tapped. | participation-list |
| `subpackageMember-mycanyu__ready.jpg` | `subpackageMember/mycanyu/mycanyu` | ready | POST /api/registration/my-joined. Three completed visits. 查看报名凭证 not tapped. | participation-list |
| `subpackageMember-mycanyuinfo__detail.jpg` | `subpackageMember/mycanyuinfo/mycanyuinfo` | detail | Deep link for an id already on the participation list. Cancel and 开始游戏 not tapped. | participation-detail |
| `subpackageMember-myinvite__empty.jpg` | `subpackageMember/myinvite/myinvite` | empty | navigateTo, stack depth 2. POST /api/user/invite_list. 还没有人接受你的邀请. onClose not called. | invite |
| `subpackageMember-order__ready.jpg` | `subpackageMember/order/order` | ready | Order history, ten rows. Pay, refund, and cancel not tapped. detailId not passed. | order-list |
| `subpackageMember-order__scroll1.jpg` | `subpackageMember/order/order` | scroll | pageScrollTo 700. | order-list |
| `subpackageMember-orderinfo__ready.jpg` | `subpackageMember/orderinfo/orderinfo` | ready | registration/info for order 96, already on the list. Pay, refund, follow, and join not tapped. | order-detail |
| `subpackageMember-orderinfo__scroll1.jpg` | `subpackageMember/orderinfo/orderinfo` | scroll | pageScrollTo 700. 联系客服 and 复制订单号 not tapped. | order-detail |
| `subpackageMember-points-history__income.jpg` | `subpackageMember/points-history/index` | income | onFilter income. Local filter. The loaded rows are all income, so the list matches 全部 and the 获得 chip is selected. | points-history |
| `subpackageMember-points-history__ready.jpg` | `subpackageMember/points-history/index` | ready | POST /api/points/list. Filter 全部. | points-history |
| `subpackageMember-signup__flipped__sim.jpg` | `subpackageMember/signup/index` | flipped | setData flipped true and qrState error. The back is a blank face with the title. _loadQr not called. No QR was issued. | ticket-wallet |
| `subpackageMember-signup__ready.jpg` | `subpackageMember/signup/index` | ready | claim-phone was intercepted. Proof against 127.0.0.1 returned blocked before navigate. Cards and 开始游戏 not tapped. QR stayed idle. | ticket-wallet |
| `subpackageMember-tixianjilu__empty.jpg` | `subpackageMember/tixianjilu/tixianjilu` | empty | POST /api/withdrawal/list. 还没有发起提现. The withdraw apply page was not opened. | withdraw-history |
| `topic-tickets__ok.jpg` | `pages/topic/tickets/index` | ok | POST /api/topic/list. Five themes. 选择 not tapped. | topic-tickets |
| `topic-tickets__open.jpg` | `pages/topic/tickets/index` | open | onOpen index 1. Local layout only. 选择 not tapped. | topic-tickets |
