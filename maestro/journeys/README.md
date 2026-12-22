# Journey flows (T1, wave-1224)

End-to-end player journeys on the DEBUG offline preview world. Each flow launches the Debug app with
`--cheinui-preview --page <id> --state <state> --en` (App/CheinPreviewLaunch.swift): the CheinHost root inside the app
bundle, no AppSession, lane samples plus the gameplay fixture world. Nothing reaches a server.

Every routed page carries the accessibility identifier `page.<id>` (`cheinPageMarker`, CheinUI/Sources/CheinRoute).
Each step waits for that marker, takes a screenshot and asserts the lane fallback ("can't be opened") is not shown.

The XCUITest twin is `Tests/AppUITests/JourneyUITests.swift`; CI runs it in `.github/workflows/journeys.yml`
(manual dispatch, or a PR labelled `journeys`).

```sh
xcodebuild build -project Questify.xcodeproj -scheme Questify -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/journeys -quiet
xcrun simctl install booted build/journeys/Build/Products/Debug-iphonesimulator/Questify.app
maestro test maestro/journeys
```

| flow | journey |
|---|---|
| 01-onboarding-login | onboarding hero, sign-in form |
| 02-home-topic-play | home → all topics → topic detail; bought topic → 开始游玩 → prep → play-session → Close → Leave |
| 03-embedded-games | 城市大富翁 / 城市迷雾 / 城市定向 open full-screen and close (content not exercised) |
| 04-roam-map | roam tab, roam map |
| 05-search | home search pill → search, type a query |
| 06-club-roles-director | clubs tab → club; club detail as visitor / member / admin; 导演台 admin vs no-permission |
| 07-registration-ticket | activity detail → 报名; 报名成功 → 查看票夹 → 票夹 |
| 08-passport-stamps | roam passport, stamp sets, city stamp |
| 09-messages-channel | dock avatar → 主页 menu → 频道, messages, channel chat |
| 10-merchant-entry | settings merchant entry, merchant intro |
| 11-settings-legal | settings, legal, privacy, about |
| 12-game-import | 导入游戏 |
| 13-studio-creator | 我的项目 (CheinUI has no page named studio) |
