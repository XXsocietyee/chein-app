# subpackageMember/mycanyu/mycanyu

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 参与详情 = 三级(记录/状态)⇒ 弹窗,由本页托管;关闭回到列表而不是回 tab。

## Actions
- `goOrder`
- `viewVoucher`: opens navigateTo /subpackageMember/signup/index

## State branches
- firstLoading
- refreshing
- item.voucherAvailable
- sceneCurrent  and  sceneCurrent.id === 'member-participation-detail'

## List fields
- `id`, `stateVariant`, `stateText`, `sourceName`, `dateText`, `typeLabel`, `sourceAddress`, `verificationText`, `voucherAvailable`

## Visible copy
- 我的参与
- 参与记录没能打开
- {{activeTab === 'all' ? '暂无参与记录' : '当前筛选暂无参与记录'}}
- 正在更新参与记录…
- 查看报名凭证

## Navigation
- switchTab /pages/member/index/index
- navigateTo /subpackageMember/signup/index

## API
- /api/registration/my-joined
