# pages/addressinfo/addressinfo

Title: 参与人信息

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第十二轮 k8 N12:手机号只认绑定的微信手机号(业主定稿),绑过就只读显示那一个

## Actions
- `saveAddress`

## State branches
- bootstrapping
- fieldErrors.fullName
- boundPhone  and  not ownPhone
- fieldErrors.mobilePhone
- not bootstrapping  and  not bootstrapError
- saving  or  saveSucceeded
- saveError

## List fields
- (none)

## Visible copy
- 参与人信息
- {{saveSucceeded ? '参与人信息已保存' : '正在保存参与人信息'}}
- 参与人信息没有保存
- 姓名
- 手机号
- 保存参与人信息

## Navigation
- redirectTo /pages/address/address

## API
- /api/user/info
- /api/user/address/info
- /api/user/address/action
