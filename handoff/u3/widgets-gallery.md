# 小组件 (widgets-gallery)
Old: `proto/pages/widgets/widgets-gallery.js`. Native: `WidgetsGalleryPage` in `L01Frame/Widgets.swift`.
**Idea:** see them on a real iPhone.
- 把城市放在桌面上, a switch 主屏幕 / 锁定屏幕 / 待机, and one iPhone outline that swipes between the three. The lower edge fades out. One white button 怎么添加.
- The widgets, in black and white: city progress (ring and percent), 连续探索 (days and seven dots), the next event (time, name, countdown, its photo on the right), lock screen circles and 下一站, StandBy clock and ring. Use the player's own numbers; without data: 还没有开始 and an empty ring.
- Remove 天色, 外观, 标注, the size captions, the app icons and the control-centre section. Those switches were for our own review.
- Tap a widget: it lifts and a small menu offers 小 / 中 / 大 where that size exists.
- 怎么添加 opens a sheet: 按住桌面空白处, 点左上角「编辑」, 搜索「城瘾」, each with a small drawing; the first one shows icons that really jiggle. 知道了. iOS does not let an app add a widget itself, so never write 添加 as if it did.
- Do not change the WidgetKit extension in this PR. If a real widget still has colour gradients, list it under "Follow-up".
**Motion:** the phone follows the finger with snap; the switch's thumb moves with it 1:1; countdown and ring draw once on appear; jiggle stops with Reduce Motion. **Haptic:** selection when the screen snaps.
**States:** normal, lock, standby, how-to, no-data, signed-out.
