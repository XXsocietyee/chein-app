# TestFlight notes: What to Test

For the next internal build from `ui/batch-1222-b34` (version `1.0.0`, build number set by the owner, see
`testflight-upload-checklist.md` step 2). Written from the changes between `ui/preview-1220` and `ui/batch-1222-b34`.
Paste one block per language into App Store Connect, without the heading. Each block is under 1,500 characters.

## zh-Hans

```text
这一版主要是修复和补齐页面。请用自己的账号试：

1. 登录：用 Apple 或手机号登录。换号码后提示会清掉，断网时发验证码不用干等。退出或换账号后，上一个账号的通知和角标都会清空。
2. 首页「附近」：主题跟着所选城市变，下面是即将开始的活动。铃铛上的数字和通知列表一致。搜索保留筛选，结果可以「加载更多」。
3. 扫码：扫通行证码或漫游码会打开对应页面。门票、订单、走过的路线、俱乐部和主题的链接也会打开 App 里的页面。
4. 主题详情：收藏、选场次和票、查看组队、写评价、看站点地图。
5. 漫游：GPS 还没定位好也能暂停或结束；锁屏后继续记录；走完一次可以再开一次。拒绝定位时页面会说明原因并给出「设置」按钮。点地点或地图标记会打开地点卡片。
6. 玩法：开始按钮总能看到；进行中可以打开工具（笔记、入场码、角色、线索、背包、记录）。不再自动播放背景音乐。
7. 城市小游戏（仅此测试版）：登录后可以打开。来电会暂停游戏。
8. 俱乐部：发帖（文字、图片、关联主题）、评论、转发。队长可以审批入队申请。
9. 消息：在聊天栏接受或拒绝消息请求；收件箱可以标记已读、免打扰、删除。上传的照片和视频不带位置、时间和设备信息。
10. 我的：昵称输入时会检查并给出建议；票夹断网时显示上次的列表；设置、隐私、登录设备页面重新做过。
11. 大字体、旁白（VoiceOver）和英文界面：请切换试一下。

这一版不能付款或购买。出问题时请截图反馈，写上页面和当时在做什么。
```

## en

```text
Mostly fixes and finished pages. Try with your own account:

1. Sign in with Apple or a phone number. Signing out or switching account clears the old account's notifications and badge.
2. Home "Nearby": themes follow the chosen city. The bell count matches Notifications. Search keeps its filters and has "Load more".
3. Scan a pass or roam code: its page opens. Ticket, order, walk, club and theme links open in the app.
4. Theme page: favourite, pick a session, see teams, review, stop map.
5. Roam: pause or end a walk while GPS loads; it keeps recording when locked; a second walk can start. Refused location shows why, with a Settings button.
6. Play: open the tools during a run (notes, entry code, cast, clues, backpack). No background music.
7. City games (test build only): open them signed in.
8. Clubs: post with text and pictures, comment, repost. Team leaders approve join requests.
9. Messages: accept or decline requests; mark read, mute, delete. Uploads carry no location or device data.
10. Me: nickname check with suggestions; ticket wallet works offline; Settings and Privacy redrawn.
11. Try large text, VoiceOver and English.

Nothing can be bought in this build. Send a screenshot, the page and what you did.
```
