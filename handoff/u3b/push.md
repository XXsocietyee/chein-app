# Notifications (push): the moment we ask, and what arrives
Drawing: `push.html`. Ids: `push-ask` (sheet), `push-lock` (prototype-only page that shows the lock screen). Start in native from
`App/RemotePushRegistrationClient.swift`, `App/NativeNotificationPermissionAdapter.swift`, `App/CityKit/CityNotifications.swift`; read them, do not copy the old look.
- **Ask once.** Only after something was signed up for or bought successfully, 0.8 s after the success page is quiet. A sample of the first real
  notification drops in at the top, the card says 开始前叫你一声 / 还有退款、报名和新消息。Buttons 打开通知 (then the system's own question) and 以后再说.
  Never ask again by ourselves: not after 以后再说, not after a system refusal. If the system already said yes or no, never show it. Not for someone in the
  middle of a game. Record "asked" per account on the device.
- **Five kinds** (server names BEFORE_START, WAITLIST_OFFER, SIGNUP_SUCCESS, REFUND, IM_MESSAGE): 「<event>快开始了 / 19:30 · place」 with the event picture;
  「<name> / 发来一条新消息」 with the sender's picture (communication notification) and **never the text of the message**; 「退款已到账 / ¥48 · event」;
  「<name>报名了<event> / 已报名 N 人」 (organisers only); 「有位置了 / <event> · 等你确认」 for a place from the waiting list (opens the event).
- Tap opens: event page (route view during the last hour), the chat, the order, the sign-up list. No reply from the lock screen.
- Long press on event-start: map with the meeting place, then 导航过去 and 打开票. In native this is a notification content extension, which needs a new
  target: write the SwiftUI view and the two `UNNotificationAction`s, list the target as "needs project change" in the PR, do not touch project.pbxproj.
- Group by chat and by event (`threadIdentifier`). App open on that same chat: no banner.
- Signed out or account switched: clear delivered notifications and the badge, and forget the device token locally; list the server call it needs.
- **Server contract** (draft server PR, doc `docs/api/push-notifications.md` in the server repository): the payload has no kind field. A tap follows `page`, a mini-program path the
  existing tap router knows. Chat pushes also carry `conversationId`, category `im.message.reply`, thread `im-<conversationId>`; the start reminder will carry category
  `event.start`. Put these names in one small file with a decoder that ignores unknown fields; off outside DEBUG until the server PR lands.
- **Sign-out:** `POST /api/device/push-token/revoke` with token, environment and bundleId only (any other key is refused), called BEFORE the session is dropped. Never send a Live Activity
  push-to-start token. The three switches in settings are `eventReminders`, `orders`, `chat` (`/api/device/push-preferences`); the settings page belongs to another lead.
**States:** ask, ask-denied-before (nothing shown), lock (stack closed / open), expanded, no-picture, long names, English.
**Motion:** the sample drops in once with a spring and stays (the drawing loops only to show it). Reduce Motion: fade. **Haptic:** none on ask.
