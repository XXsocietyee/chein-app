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
This build is mostly fixes and finished pages. Please try with your own account:

1. Sign-in: Apple or phone number. The message clears when you change the number; sending a code offline makes you wait no longer. Signing out or switching account clears the old account's notifications and badge.
2. Home "Nearby": themes follow the chosen city, upcoming events below. The bell count matches the Notifications list. Search keeps its filters; results have "Load more".
3. Scanning: a pass or roam code opens its page. Links to tickets, orders, finished walks, clubs and themes open in the app.
4. Theme page: favourite, pick a session and ticket, see open teams, write a review, view the stop map.
5. Roam: pause or end a walk while GPS is still loading; it keeps recording with the phone locked; start a second walk after one ends. If location is refused, the page says why and offers Settings. Tap a place or pin to open its card.
6. Play: the start buttons always show; during a run open the tools (notes, entry code, cast, clues, backpack, records). No background music starts by itself.
7. City games (this test build only): open them while signed in. A phone call pauses the game.
8. Clubs: post with text, pictures and a linked theme; comment; repost. Team leaders can approve join requests.
9. Messages: accept or decline message requests in the chat bar; in the inbox mark read, mute, delete. Uploaded photos and videos carry no location, time or device data.
10. Me: the nickname is checked as you type, with suggestions; the ticket wallet shows the last list offline; Settings, Privacy and signed-in devices are redrawn.
11. Large text, VoiceOver and English: please switch them on and look.

Nothing can be paid for or bought in this build. Send a screenshot with the page and what you were doing.
```
