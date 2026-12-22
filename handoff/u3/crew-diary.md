# 本周城市日记 (crew-diary)
Old: `proto/pages/bets-passport/recaps.js` (diaryBody, consent sheet `bp-consent`). Native: `CrewDiaryPage` in `L05Journey/RecapPages.swift`.
**Idea:** seven days, one large photo a day.
- The day's photo fills the top 450 pt, under the status bar. On it: back, a glass pill with the club or team name (menu to switch), share; bottom left the place in small and 周六 in 52 pt.
- Seven day circles on the photo's lower edge: days with photos show one, empty days only the number. Tap = that day; swipe the row = another week.
- Under it who went where: 46 pt picture, name, place and what happened (盖到「老」, 走完夜行第 3 章), a small photo. Tap the photo = full screen, tap again = back to its place. Tap the name = profile.
- A day without anyone: dark ground, 没有人出门, no call to action. A whole empty week: 这周还没人出门 and 看看俱乐部活动.
- Drop the four statistics, the photo grid and the faces row.
- First visit: the sheet 让大家看到你去了哪？ with one switch per group, what is shown (去过的地方、照片和印章) and what is not (实时位置和走过的路线), 开始分享 / 先不用. All switches start off; the drawing shows one turned on. Later it is reached from the pill's menu: 分享设置. Your own entries: long press → 从日记删除.
**Motion:** day change = photo cross-fade .35 s and the big word rolls up; the photo opens from its thumbnail (zoom transition); the header photo stretches when pulled. **Haptic:** selection per day.
**States:** normal, friends, empty, empty-day, not-sharing, consent, photo-open, loading, signed-out.
**Accessibility:** text on photos keeps 4.5:1 through the gradient; day circles read 周五，苏州河，3 人.
