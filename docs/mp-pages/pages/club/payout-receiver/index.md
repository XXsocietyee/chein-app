# pages/club/payout-receiver/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `onBind`: says 绑定个人收款 / 收入将分账到你本人的微信，绑定后可随时解除。
- `onUnbind`

## State branches
- state === 'loading'
- view.pauseText
- view.payoutText
- view.pageState === 'unbound'
- view.pageState not == 'unbound'  and  view.canUnbind

## List fields
- (none)

## Visible copy
- 个人收款
- 个人收款加载失败
- 没有找到这个俱乐部
- 还没有自己的俱乐部
- 状态
- 原因
- 收款
- 同意并绑定
- 重新绑定
- 解除绑定

## Navigation
- reLaunch /pages/index/index
- navigateTo /pages/club/create/index

## API
- /api/club/settlement/mine
- /api/club/personal-receiver/status
- /api/club/personal-receiver/bind
- /api/club/personal-receiver/unbind
