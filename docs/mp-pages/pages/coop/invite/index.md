# pages/coop/invite/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 发送被驳(条款/主题没配好)时给出路:去专业编辑器改主题票价与内容,保存后回工作台重发

## Actions
- `queryOriginalInvite`
- `checkUnknownInvites`
- `discoverOriginalInvites`
- `moreOriginalInvites`
- `retryTopics`
- `switchShareMode`
- `retryTargets`
- `toggleTarget`
- `goNearby`
- `sendInvite`
- `goEditTopic`
- `confirmInvite`: calls /api/coop/invite; says 部分对象本次未提交 / 部分邀请结果待确认 / 协作邀请已发送

## State branches
- topicsState === 'login'  or  targetsState === 'login'
- sendReceipt
- unknownTargets.length
- unknownTargets.length  or  receiptLoading  or  receiptError  or  receiptRows.length
- receiptError
- receiptHasMore
- topicsRefreshing
- topicsErrorText  and  topicsState === 'ready'
- topicId  and  not myTopics.length
- topicClosed
- shareMode === 0
- shareMode === 2
- selected.length
- targetsRefreshing
- targetsErrorText  and  targetsState === 'ready'
- targetsState === 'loading'
- not clubs.length
- not merchants.length
- activeType === 0  and  topicId  and  (supplyStationRequired  or  supplyTopicState === 'loading'  or  supplyTopicState === 'error')
- supplyTopicState === 'loading'
- not selected.length
- item.supplyState === 'loading'
- activeType not == 1  and  not presetTarget
- not topicId
- supplyStationRequired
- sendResult
- sendResult  and  topicId  and  not sendRecruitClosed

## List fields
- `name`, `toId`, `id`, `logo`, `memberId`, `supplyError`, `supplyStations`, `supplyStationIndex`, `supplyStationName`

## Visible copy
- 发起协作邀请
- 登录后发起协作邀请
- 邀请结果仍待确认
- 当前身份不能读取主题
- 主题加载失败
- 还没有可关联的主题
- 当前身份不能查看合作对象
- 合作对象加载失败
- 还没有可邀请的俱乐部
- 还没有可合作的商家
- 无法确认主题
- 据点读取失败
- 暂无已确定据点
- 编辑邀约语
- 查询结果
- 查看已发出邀请
- 加载更多
- ① 关联主题
- 正在刷新主题…
- 重试
- 该主题不在招商期
- ② 合作条款
- 引流合作（不产生现金结算）
- ③ 邀请对象
- 正在刷新合作对象…
- 已选定，发送前不可更换
- 已锁定
- 核销据点
- 每条邀约明确选择一个据点；商家接受后冻结，订单间不能重复使用。
- 先选择合作商家，再选择该商家的已确定据点。
- 附近商家 · 含未入驻商家可电话联系
- 请先选择主题
- 邀请对象 · 已锁定
- 拟议条款 · 对方接受并成单后锁定
- 协作邀请
- 对方会在「收到的」中确认本次协作。
- 邀请语
- 主题条款没配好？去编辑主题(票价/内容)

## Navigation
- redirectTo /pages/coop/list/index

## API
- /api/coop/invite/request
- /api/coop/invite/requests
- /api/topic/list
- /api/coop/supply-stations
- /api/merchant/clubs
- /api/club/merchants
- /api/coop/invite
