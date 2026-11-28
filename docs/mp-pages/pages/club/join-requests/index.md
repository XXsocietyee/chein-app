# pages/club/join-requests/index

Title: (no navigation title)

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- (no section comments)

## Actions
- `reject`
- `approve`

## State branches
- introText
- state === 'loading'
- refreshing
- staleError
- requests.length === 0
- item.joinMessageText
- actionErrorMemberId === item.memberId

## List fields
- `requestTimeText`, `memberId`, `joinMessageText`

## Visible copy
- 入会申请
- 入会申请加载失败
- 网络连接失败
- 入会申请暂未更新
- 暂无待审申请
- 这次处理没有完成
- 正在更新入会申请…

## Navigation
- redirectTo /pages/club/detail/index
- switchTab /pages/talent/list/index

## API
- /api/club/join-requests
- /api/club/join-request/approve
- /api/club/join-request/reject
