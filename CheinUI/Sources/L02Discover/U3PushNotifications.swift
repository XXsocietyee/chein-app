import SwiftUI
import MapKit
import CheinDesign
import CheinAssets
#if canImport(UserNotifications)
import UserNotifications
#endif

// u3b · what arrives (handoff/u3b/push.md, drawing push.html columns 2–3, prototype pages/zzzzzz-u3/push.js `push-lock`).
// The lock screen itself is the system's: `push-lock` is a prototype-only page, so native has #Previews of the cards and
// no route. Real notifications are drawn by iOS from the payload; what this file adds:
//   - `U3PushNotificationCard`: the sample in the ask (and the previews), drawn like a system notification
//   - `U3PushCategories`: `event.start` with 导航过去 / 打开票, `im.message.reply` with no actions (no reply from the
//     lock screen); merged into the categories already registered, never replacing them
//   - `U3PushStartExpandedView`: the long-press view for 快开始了 (map with the meeting place), for a notification
//     content extension target that does not exist yet (PR: "Needs project change")
//   - `U3PushLocalClear`: sign-out / account switch clears delivered notifications and the badge.
// Five kinds: 「<event>快开始了 / 19:30 · place」 (event picture) · 「<name> / 发来一条新消息」 (sender's picture, never the
// text) · 「退款已到账 / ¥48 · event」 · 「<name>报名了<event> / 已报名 N 人」 (organisers) · 「有位置了 / <event> · 等你确认」.

// MARK: - Sample notifications (DEBUG / #Preview / the ask's sample only)

struct U3PushSample: Identifiable, Hashable {
    enum Kind: String, Hashable { case start, message, refund, signup, waitlist }
    let kind: Kind
    let title: CheinCopy
    let when: CheinCopy
    let body: CheinCopy
    /// Event picture (start) shown as a thumbnail on the trailing side.
    var thumbnail: String? = nil
    /// Person picture (message, sign-up), with the app mark on its corner.
    var person: String? = nil
    var letter: String = ""
    var id: String { kind.rawValue }
}

enum U3PushSamples {
    private static func names(_ state: String) -> (event: CheinCopy, who: CheinCopy, host: CheinCopy) {
        state == "long-names"
            ? (CheinCopy(zh: "苏州河胶片计划 · 冬至夜跑与老厂房摄影特别场", en: "Suzhou Creek Film Project · Winter Solstice Night Run & Old Factory Photo Special"),
               CheinCopy(zh: "欧阳千山暮雪", en: "Ouyang Qianshan Muxue"), CheinCopy(zh: "司马长风", en: "Sima Changfeng"))
            : (CheinCopy(zh: "外滩夜行", en: "Bund Night Walk"), CheinCopy(zh: "阿柚", en: "Ayou"), CheinCopy(zh: "林野", en: "Lin Ye"))
    }

    static func start(state: String) -> U3PushSample {
        let n = names(state)
        return U3PushSample(kind: .start,
                            title: CheinCopy(zh: "\(n.event.zh)快开始了", en: "\(n.event.en) starts soon"),
                            when: U3PushCopy.now,
                            body: CheinCopy(zh: "19:30 · 老码头", en: "19:30 · Old Wharf"),
                            thumbnail: state == "no-picture" ? nil : "club_apply_hero.jpg")
    }

    /// The lock screen, newest first (drawing order). `waitlist` adds 有位置了 on top.
    static func lock(state: String) -> [U3PushSample] {
        let n = names(state)
        let bare = state == "no-picture"
        var list = [
            start(state: state),
            U3PushSample(kind: .message, title: n.who, when: CheinCopy(zh: "12 分钟前", en: "12 min ago"),
                         body: CheinCopy(zh: U3PushDisplay.messageBodyZh, en: U3PushDisplay.messageBodyEn),
                         person: bare ? nil : "member/memoji-2.webp", letter: String(n.who.zh.prefix(1))),
            U3PushSample(kind: .refund, title: CheinCopy(zh: "退款已到账", en: "Refund received"), when: CheinCopy(zh: "16:40", en: "16:40"),
                         body: state == "long-names"
                            ? CheinCopy(zh: "¥48 · \(n.event.zh)", en: "¥48 · \(n.event.en)")
                            : CheinCopy(zh: "¥48 · 苏州河胶片计划", en: "¥48 · Suzhou Creek Film Project")),
            U3PushSample(kind: .signup, title: CheinCopy(zh: "\(n.host.zh)报名了\(n.event.zh)", en: "\(n.host.en) signed up for \(n.event.en)"),
                         when: CheinCopy(zh: "15:21", en: "15:21"), body: CheinCopy(zh: "已报名 18 人", en: "18 signed up"),
                         person: bare ? nil : "member/memoji-1.webp", letter: String(n.host.zh.prefix(1)))
        ]
        if state == "waitlist" {
            list.insert(U3PushSample(kind: .waitlist, title: CheinCopy(zh: "有位置了", en: "A place opened up"), when: U3PushCopy.now,
                                     body: CheinCopy(zh: "武康路夜读 · 等你确认", en: "Wukang Road Night Reading · confirm your place")), at: 0)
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
    @ScaledMetric(relativeTo: .subheadline) private var lead: CGFloat = 38
    @ScaledMetric(relativeTo: .subheadline) private var badge: CGFloat = 16
    let sample: U3PushSample
    var flat = false

    var body: some View {
        HStack(spacing: 11) {
            leading
            VStack(alignment: .leading, spacing: 1) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(sample.title.text(lang))
                        .font(.chein(.subhead, weight: .semibold))
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(sample.when.text(lang))
                        .font(.chein(.caption))
                        .foregroundStyle(.secondary)
                }
                Text(sample.body.text(lang))
                    .font(.chein(.subhead))
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(.primary)
            if let thumbnail = sample.thumbnail {
                CheinPicture(thumbnail)
                    .frame(width: lead, height: lead)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .accessibilityHidden(true)
            }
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

    @ViewBuilder private var leading: some View {
        switch sample.kind {
        case .message, .signup:
            face
                .frame(width: lead, height: lead)
                .overlay(alignment: .bottomTrailing) {
                    Text(verbatim: "瘾")
                        .font(.chein(.caption, weight: .heavy))
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.white)
                        .frame(width: badge, height: badge)
                        .background(Color.black, in: RoundedRectangle(cornerRadius: badge * 0.28, style: .continuous))
                        .offset(x: 3, y: 3)
                }
                .accessibilityHidden(true)
        default:
            U3PushAppMark()
        }
    }

    @ViewBuilder private var face: some View {
        if let person = sample.person {
            CheinPicture(person).clipShape(Circle())
        } else {
            // No coloured letter avatars: a grey circle with a white letter.
            Circle().fill(.quaternary)
                .overlay { Text(sample.letter).font(.chein(.subhead, weight: .semibold)).foregroundStyle(.white).minimumScaleFactor(0.5) }
        }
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
        let start = UNNotificationCategory(identifier: U3PushContract.startCategory, actions: [navigate, ticket],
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

// MARK: - Long press on 快开始了 (notification content extension)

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
#Preview("push-lock · no-picture") { U3PushLockPreview(state: "no-picture") }
#Preview("push-lock · long names") { U3PushLockPreview(state: "long-names") }
#Preview("push-lock · English") { U3PushLockPreview(state: "lock-open", lang: .en) }
#Preview("push-lock · signed-out (cleared)") { U3PushLockPreview(state: "signed-out") }
#Preview("push-lock · AX5") { U3PushLockPreview(state: "lock-open").dynamicTypeSize(.accessibility5) }
#endif
