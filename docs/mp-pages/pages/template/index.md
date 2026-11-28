# pages/template/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 发布展开时渐隐，返回时上浮回落。

## Actions
- `goInbox`: opens navigateTo /subpackageB/pages/im/list/index
- `retryMerchantAccess`
- `openPublishSheet`

## State branches
-  isMerchant
- operationScope  and  merchantAccessError
- isMerchant  and  (not operationScope  or  canManageMerchantProjects)
- isMerchant

## List fields
- (none)

## Visible copy
- 模板

## Navigation
- navigateTo /pages/search2/index
- navigateTo /subpackageB/pages/im/list/index

## API
- /api/merchant/access/me
- /api/publish/home
