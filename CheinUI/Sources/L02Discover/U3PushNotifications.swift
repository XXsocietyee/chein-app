import SwiftUI
import MapKit
import CheinDesign
import CheinRoute
#if canImport(UserNotifications)
import UserNotifications
#endif

// u3b · what arrives (handoff/u3b/push.md, drawing push.html columns 2–3, prototype pages/zzzzzz-u3/push.js `push-lock`).
// The lock screen itself is the system's: `push-lock` is a prototype-only page, so native has #Previews of the cards and
// no route. Real notifications are drawn by iOS from the payload; what this file adds:
//   - `U3PushNotificationCard`: the sample in the ask (and the previews), drawn like a system notification
//   - `U3PushCategories`: `event.start` with 导航过去 / 打开票 (once the push says which event it is), `im.message.reply` with no actions (no reply from the
//     lock screen); merged into the categories already registered, never replacing them
//   - `U3PushStartExpandedView`: the long-press view for the start reminder (map with the meeting place), for a notification
//     content extension target that does not exist yet (PR: "Needs project change")
//   - `U3PushLocalClear`: sign-out / account switch clears delivered notifications and the badge.
// The words are the server's (docs/api/push-notifications.md in the server repository), Chinese only:
// 活动即将开始 · <name>发来一条消息 (never the text) · 退款已处理 · 报名成功 · 候补名额通知. No pictures: the server attaches none.

/// One switch for the whole server contract: on where samples are allowed (previews, CheinHost), off in every signed-in
/// build until the server PR is merged and live (u3b README: not live → hidden, not faked).
enum U3PushCapability {
    static var serverContract: Bool { CheinData.samplesAllowed }
    /// 导航过去 / 打开票 on the start reminder. Off everywhere until the server sends `activityId` with it (agreed 12-22,
    /// comes with the server's push draft).
    static let startActions = false
}

// MARK: - Sample notifications (DEBUG / #Preview / the ask's sample only)

struct U3PushSample: Identifiable, Hashable {
    enum Kind: String, Hashable { case start, message, refund, signup, waitlist }
    let kind: Kind
    let title: CheinCopy
    let when: CheinCopy
    let body: CheinCopy
    var id: String { kind.rawValue }
}

enum U3PushSamples {
    private static func names(_ state: String) -> (event: CheinCopy, who: CheinCopy) {
        state == "long-names"
            ? (CheinCopy(zh: "苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场", en: "Suzhou Creek Film Project · Winter Solstice Night Run & Old Factory Photo Special"),
               CheinCopy(zh: "欧阳千山暮雪", en: "Ouyang Qianshan Muxue"))
            : (CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), CheinCopy(zh: "阿柚", en: "Ayou"))
    }

    static func start(state: String) -> U3PushSample { start(event: names(state).event) }

    static func start(event: CheinCopy) -> U3PushSample {
        U3PushSample(kind: .start, title: CheinCopy(zh: "活动即将开始", en: "Starting soon"), when: U3PushCopy.now,
                     body: CheinCopy(zh: "\(event.zh) 即将开始，请准时到场", en: "\(event.en) is about to start. Please be on time"))
    }

    /// The lock screen, newest first (drawing order). `waitlist` adds the offered place on top.
    static func lock(state: String) -> [U3PushSample] {
        let n = names(state)
        var list = [
            start(state: state),
            U3PushSample(kind: .message, title: CheinCopy(zh: "", en: ""), when: CheinCopy(zh: "12 分钟前", en: "12 min ago"),
                         body: CheinCopy(zh: n.who.zh + U3PushDisplay.messageBodyZh, en: n.who.en + " " + U3PushDisplay.messageBodyEn)),
            U3PushSample(kind: .refund, title: CheinCopy(zh: "退款已处理", en: "Refund processed"), when: CheinCopy(zh: "16:40", en: "16:40"),
                         body: CheinCopy(zh: "退款 ¥48.00 已退回，到账时间以支付渠道通知为准。", en: "¥48.00 was returned. Your payment provider decides when it arrives.")),
            U3PushSample(kind: .signup, title: CheinCopy(zh: "报名成功", en: "You’re signed up"), when: CheinCopy(zh: "15:21", en: "15:21"),
                         body: CheinCopy(zh: "\(n.event.zh) 报名成功", en: "You’re in: \(n.event.en)"))
        ]
        if state == "waitlist" {
            list.insert(U3PushSample(kind: .waitlist, title: CheinCopy(zh: "候补名额通知", en: "A place opened up"), when: U3PushCopy.now,
                                     body: CheinCopy(zh: "你已获得活动候补名额，请在候补截止时间前完成报名。", en: "You have a place from the waiting list. Sign up before it expires.")), at: 0)
        }
        return list
    }
}

// MARK: - One notification, drawn like the system's

/// The app's mark: a black rounded square with 瘾 (the app icon stand-in of the drawing).
struct U3PushAppMark: View {
    @ScaledMetric(relativeTo: .subheadline) private var size: CGFloat = 38
    var body: some View {
        Text(verbatim: "瘾")
            .font(.chein(.title3, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color.black, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

struct U3PushNotificationCard: View {
    @Environment(\.cheinLang) private var lang
    let sample: U3PushSample
    var flat = false

    var body: some View {
        HStack(spacing: 11) {
            U3PushAppMark()
            VStack(alignment: .leading, spacing: 1) {
                // A chat push has no title: its one line takes the title's place.
                let title = sample.title.text(lang)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title.isEmpty ? sample.body.text(lang) : title)
                        .font(.chein(.subhead, weight: title.isEmpty ? .regular : .semibold))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(sample.when.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(.secondary)
                }
                if !title.isEmpty {
                    Text(sample.body.text(lang))
                        .font(.chein(.subhead))
                        .lineLimit(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .foregroundStyle(.primary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            if !flat { RoundedRectangle(cornerRadius: 24, style: .continuous).fill(.regularMaterial) }
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Categories (needs registration at launch: PR "Needs project change")

#if os(iOS)
public enum U3PushCategories {
    static func make(english: Bool) -> Set<UNNotificationCategory> {
        let navigate = UNNotificationAction(identifier: U3PushContract.startNavigateAction,
                                            title: english ? "Directions" : "导航过去",
                                            options: [.foreground],
                                            icon: UNNotificationActionIcon(systemImageName: "location.north"))
        let ticket = UNNotificationAction(identifier: U3PushContract.startTicketAction,
                                          title: english ? "Open Ticket" : "打开票",
                                          options: [.foreground],
                                          icon: UNNotificationActionIcon(systemImageName: "ticket"))
        let start = UNNotificationCategory(identifier: U3PushContract.startCategory, actions: U3PushCapability.startActions ? [navigate, ticket] : [],
                                           intentIdentifiers: [], options: [])
        // No reply from the lock screen: the chat category carries no action.
        let message = UNNotificationCategory(identifier: U3PushContract.messageCategory, actions: [],
                                             intentIdentifiers: [], options: [])
        return [start, message]
    }

    /// Adds ours to what is registered already. `setNotificationCategories` replaces the whole set, so a plain call
    /// would drop CityNotifications' shield category (and the other way round).
    public static func register(english: Bool) async {
        guard U3PushCapability.serverContract else { return }
        let center = UNUserNotificationCenter.current()
        let ours = make(english: english)
        let ids = Set(ours.map(\.identifier))
        let kept = await center.notificationCategories().filter { !ids.contains($0.identifier) }
        center.setNotificationCategories(kept.union(ours))
    }
}

/// Sign-out / account switch, the local half (steps clearDelivered + clearBadge). The revoke call goes out before this,
/// while the session is still valid; forgetting the device token is the host's (App/DevicePushTokenUpload).
public enum U3PushLocalClear {
    @MainActor public static func run() async {
        let center = UNUserNotificationCenter.current()
        center.removeAllDeliveredNotifications()
        try? await center.setBadgeCount(0)
    }
}
#endif

// MARK: - Long press on the start reminder (notification content extension)

/// Where to meet. Not in the server contract yet: the start reminder needs it (PR "Endpoints needed").
struct U3PushMeetingPlace: Equatable {
    let name: String
    let latitude: Double
    let longitude: Double

    /// Proposed payload key `meetingPlace: {name, latitude, longitude}`; anything else is ignored.
    static func decode(userInfo: [AnyHashable: Any]) -> U3PushMeetingPlace? {
        guard let raw = userInfo["meetingPlace"] as? [String: Any],
              let name = raw["name"] as? String, !name.isEmpty,
              let latitude = (raw["latitude"] as? NSNumber)?.doubleValue,
              let longitude = (raw["longitude"] as? NSNumber)?.doubleValue,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        return U3PushMeetingPlace(name: name, latitude: latitude, longitude: longitude)
    }
}

/// The expanded start reminder: the meeting place on a map, then the notification itself. The two actions
/// (导航过去 / 打开票) are the system's action buttons from `U3PushCategories`, not drawn here.
struct U3PushStartExpandedView: View {
    @ScaledMetric(relativeTo: .body) private var mapHeight: CGFloat = 210
    let sample: U3PushSample
    let place: U3PushMeetingPlace?

    var body: some View {
        VStack(spacing: 0) {
            if let place {
                let point = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
                Map(initialPosition: .region(MKCoordinateRegion(center: point, latitudinalMeters: 900, longitudinalMeters: 900)),
                    interactionModes: []) {
                    Marker(place.name, systemImage: "figure.wave", coordinate: point)
                        .tint(.white)
                }
                .mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
                .frame(height: mapHeight)
                .accessibilityLabel(place.name)
            }
            U3PushNotificationCard(sample: U3PushSample(kind: .start, title: sample.title, when: CheinCopy(zh: "", en: ""),
                                                        body: sample.body), flat: true)
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
        }
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Previews: the lock screen states (prototype `push-lock`)

#if DEBUG
private struct U3PushLockPreview: View {
    let state: String
    var lang: CheinLang = .zh
    @State private var open = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(lang == .en ? "Sat, Dec 19" : "12月19日 周六").font(.chein(.body, weight: .semibold))
                Text(verbatim: "18:58").font(.chein(.largeTitle, weight: .semibold)).monospacedDigit()
            }
            .foregroundStyle(.white)
            .padding(.top, 24)
            Spacer(minLength: 24)
            if state != "signed-out" {
                let list = U3PushSamples.lock(state: state)
                Button {
                    withAnimation(CheinMotion.pop) { open.toggle() }
                } label: {
                    VStack(spacing: open ? 8 : -54) {
                        ForEach(Array(list.enumerated()), id: \.element.id) { index, sample in
                            if open || index < 3 {
                                U3PushNotificationCard(sample: sample)
                                    .scaleEffect(open ? 1 : 1 - CGFloat(index) * 0.05, anchor: .bottom)
                                    .opacity(open ? 1 : 1 - Double(index) * 0.22)
                                    .zIndex(Double(10 - index))
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lang == .en ? "\(list.count) notifications" : "\(list.count) 条通知")
                .padding(.horizontal, 12)
                .padding(.bottom, 96)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // p8 (gameplay/cover-9914401) is not bundled in CheinAssets: a dark stand-in.
        .background(LinearGradient(colors: [.black.opacity(0.6), .black], startPoint: .top, endPoint: .bottom))
        .environment(\.cheinLang, lang)
        .preferredColorScheme(.dark)
        .onAppear { open = state == "lock-open" || state == "waitlist" }
    }
}

private struct U3PushExpandedPreview: View {
    var body: some View {
        U3PushStartExpandedView(sample: U3PushSamples.start(state: "lock"),
                                place: U3PushMeetingPlace(name: "老码头", latitude: 31.2196, longitude: 121.5005))
            .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            .padding(12)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(Color.black)
            .preferredColorScheme(.dark)
    }
}

#Preview("push-lock · lock (stack closed)") { U3PushLockPreview(state: "lock") }
#Preview("push-lock · lock-open") { U3PushLockPreview(state: "lock-open") }
#Preview("push-lock · expanded") { U3PushExpandedPreview() }
#Preview("push-lock · waitlist") { U3PushLockPreview(state: "waitlist") }
#Preview("push-lock · long names") { U3PushLockPreview(state: "long-names") }
#Preview("push-lock · English") { U3PushLockPreview(state: "lock-open", lang: .en) }
#Preview("push-lock · signed-out (cleared)") { U3PushLockPreview(state: "signed-out") }
#Preview("push-lock · AX5") { U3PushLockPreview(state: "lock-open").dynamicTypeSize(.accessibility5) }
#endif
