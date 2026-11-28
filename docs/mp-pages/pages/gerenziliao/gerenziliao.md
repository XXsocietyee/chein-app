# pages/gerenziliao/gerenziliao

Title: 个人资料

Source files: the page wxml, js, and json. Hosts, keys, and user data are omitted.

## Sections
- 第九轮 m1-9:头像走微信头像选择器(用微信头像 / 相册 / 拍照),选完照旧裁剪、上传、审核
- 只有未通过时才提示;审核中新头像直接显示,不再写「复核中」
- V3-33(2026-11-09 业主「这个要居中 看起来不对称」):更换背景从右侧悬浮挪到名字下方,随头像一列居中
- 第十二轮 k9(p1 N-9):没写介绍时与其它行一样一行「未填写」;「介绍一下你自己」只在编辑框里做占位
- 个人介绍
- 探索作品
- 联系二维码
- 昵称

## Actions
- `changeHeroBg`
- `openPop4`
- `openPop`
- `openPop2`
- `openPop3`
- `navigateToCategorySelect`
- `saveInfo`
- `confirm`
- `deleteCasePic`
- `uploadCasePics`
- `confirm2`
- `deleteWechat`
- `uploadWechat`
- `confirm3`
- `retryNicknameCheck`
- `moreNicknameSuggestions`
- `pickNicknameSuggestion`
- `confirm4`

## State branches
- loading  and  not loaded
- refreshing
- avatarReviewText
- userInfo.introduction
- casePicsList.length > 0
- index < 3
- userInfo.wechat
- categoryList.length > 0
- saving  or  saveSucceeded
- saveError
- tempCasePics.length < 9
- tempWechat
- not tempWechat
- nicknameState === 'error'
- nicknameState === 'taken'  or  nicknameSuggestions.length
- nicknameSuggestError

## List fields
- `categoryName`

## Visible copy
- {{saveSucceeded ? '资料已保存' : '正在保存资料'}}
- 资料没有保存
- 个人介绍
- 探索作品
- 联系二维码
- 昵称
- 没拿到推荐
- 正在确认个人资料…
- 更换背景
- 未填写
- 手机号
- 路线偏好
- 完成
- 上传
- 路线照片
- 重新检查

## Navigation
- switchTab /pages/member/index/index

## API
- /api/user/nickname/check
- /api/user/nickname/suggest
- /api/user/info
- /api/user/profile/review
- /api/user/update
- /api/getwxbindphone
