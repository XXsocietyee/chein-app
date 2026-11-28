# subpackageMember/appeal-mine/index

Title: 我的申诉

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `openReputation`
- `openAppeal`: opens navigateTo /pages/play/index

## State branches
- state === 'login'
- reputation
- state === 'loading'
- not rows.length
- item.sub
- rows.length

## List fields
- `topicId`, `sessionId`, `title`, `tagText`, `tagTone`, `sub`

## Visible copy
- 我的申诉
- 登录后查看申诉
- 申诉记录加载失败
- 还没有申诉记录
- {{tab === 'decided' ? '还没有已有结论的申诉' : '没有处理中的申诉'}}
- 账号信誉
- 已经到底了
- 正常
- 可以组队和报名赛事
- 受限
- 暂时不能申请公开招募队伍和报名赛事

## Navigation
- navigateTo /pages/play/index
- switchTab /pages/member/index/index

## API
- /api/member/reputation
- /api/orient/scoring/mine
