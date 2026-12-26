# 发行说明（简体中文）

树上的版本：`1.0.0`（`Config/Base.xcconfig`）；每次上传都会提高构建号（见 `testflight-upload-checklist.md` 第 2 步）。未提交。这是 App Store Connect 的「新功能」草稿。

```text
首个版本。按住「走起」，走一走，点亮这座城。盖章、集徽章，收进护照；加入俱乐部；到场出示门票。

定位是精确位置，不用来追踪你。你开始漫游后，路线会在后台继续记录，系统会显示定位标志，直到你暂停或结束。

此版本不收任何款项，不出售数字商品，也不提供密码登录。演示账号为 —。
```

支持网址、隐私政策网址和审核密码均为 —。

2026-12-26 按 `ui/batch-1222-b34` 核对：后台定位见 `Config/Info.plist` 的 `UIBackgroundModes` 和 `Config/Base.xcconfig` 的定位说明；不收款见 `Core/ReleaseCommerce.swift`（`v1NoPurchase`）；Release 没有密码登录见 `App/LoginView.swift`。
