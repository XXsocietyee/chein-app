# subpackageMember/signup/index

Title: 票夹

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- j6 F3(第十轮 owner):票夹读失败要看得见并能重试,不按「加载失败留白」
- PR10 F-W1-12:未登录(无会话 / 401)给登录引导,不与加载失败一起留白
- F13:即将开始 / 退款中的票整卡置灰、不能点(aria-disabled),标签写「M月D日开始」/「退款中」
- x-fix2 P-18:没封面不拿假路线图充数(k8 F13),但卡身也不留一大块空:放一枚票夹插画
- l-after 镜面:卷页时一道跟着手指走的高光带(--sx),静止时不出
- 2026-10-29 业主:码居中、码心黑色 logo、彩色波动效(cy-dot-qr);翻到背面才挂画布
- 第十二轮 k8 F13:只在真的在取码时写「生成中…」,没翻面(idle)不留一句永远不会填上的话
- 人数拿不到就不写,不补 0/0

## Actions
- `goExplore`: opens switchTab /pages/index/index
- `goMe`: opens switchTab /pages/member/index/index
- `onCardTap`
- `retryQr`
- `goMyTeam`: opens navigateTo /pages/team/detail/index
- `goTicket`

## State branches
- wbg[0]
- wbg[1]
- meAvatar
- focusState === 'loading'
- walletState === 'ready'  and  (not focusState  or  focusState === 'ready')
- item.wTag
- item.wImg
- index === currentSwiperTicket  and  not item.wLocked
- not item.topicCompleted
- qrState === 'ready'  and  flipped
- item.wExpiry
- currentTeam
- currentTeam.title
- currentTeam.joinedCount not == null  and  currentTeam.maxMembers not == null
- walletState === 'ready'  and  ticketList.length  and  not ticketList[currentSwiperTicket].wNoGame  and  not ticketList[currentSwiperTicket].wLocked
- not reduced
- walletState === 'ready'

## List fields
- `wLocked`, `wTitle`, `wColor`, `wSub`, `wTag`, `wImg`, `wKey`, `wExpiry`

## Visible copy
- 未定位到原报名凭证
- 票夹没能打开
- 登录后查看票夹
- 还没有票
- 票夹
- 重新生成
- 生成中…
- 我的队伍

## Navigation
- navigateTo /pages/team/detail/index
- switchTab /pages/index/index
- switchTab /pages/member/index/index

## API
- /api/registration/info
- /api/verify/dyncode/issue
- /api/team/my
- /api/registration/list
