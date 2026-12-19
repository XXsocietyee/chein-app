import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Why a club-loop call did not produce a value.
public enum ClubLoopFailure: Error, Equatable, Sendable {
    /// The server switch is off (or the flag read failed). Nothing was sent.
    case featureOff(ClubLoopFeature)
    case notConfigured
    /// The China production host has not reviewed these routes yet. Nothing was sent.
    case productionRefused
    case signedOut
    /// Client-side validation failed. Nothing was sent.
    case invalidInput(String)
    /// The server refused it. `reason` is the stable code (`data.reason`, `data.errorCode` or root `errorCode`).
    case rejected(status: Int, reason: String?, message: String?, facts: ClubCheckinRefusalFacts?)
    /// A read did not reach the server or came back unreadable.
    case offline
    /// A write was sent but its outcome is not known; the next attempt must reuse the same request.
    case unknown
    case malformed

    public var reason: String? {
        if case .rejected(_, let reason, _, _) = self { return reason }
        return nil
    }
}

/// zh / en text for a failure. Server text is not translated, so the copy comes from the stable reason code.
public struct ClubLoopMessage: Equatable, Sendable {
    public let zh: String
    public let en: String

    public init(zh: String, en: String) { self.zh = zh; self.en = en }

    public static func of(_ failure: ClubLoopFailure) -> ClubLoopMessage {
        switch failure {
        case .featureOff: return .init(zh: "这项功能暂未开放", en: "This feature isn't available yet")
        case .notConfigured, .productionRefused: return .init(zh: "当前版本暂不支持", en: "Not available in this version")
        case .signedOut: return .init(zh: "请先登录", en: "Please sign in first")
        case .invalidInput: return .init(zh: "请检查填写的内容", en: "Please check what you entered")
        case .offline: return .init(zh: "网络不太好，请稍后重试", en: "Connection problem. Try again shortly")
        case .unknown: return .init(zh: "结果还没确认，请刷新查看", en: "Not confirmed yet. Refresh to check")
        case .malformed: return .init(zh: "服务暂时不可用", en: "Service unavailable right now")
        case .rejected(_, let reason, let message, let facts):
            if let mapped = reason.flatMap({ Self.reasons[$0] }) { return mapped(facts) }
            let generic = ClubLoopMessage(zh: "操作没有成功，请稍后重试", en: "That didn't work. Try again later")
            guard let message = message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty else { return generic }
            return ClubLoopMessage(zh: message, en: generic.en)
        }
    }

    private static let reasons: [String: (ClubCheckinRefusalFacts?) -> ClubLoopMessage] = [
        // RSVP / invite / photo wall
        "EVENT_NOT_FOUND": { _ in .init(zh: "活动不存在或已下线", en: "This event isn't available") },
        "MEMBERS_ONLY": { _ in .init(zh: "仅限俱乐部成员", en: "For club members only") },
        "EVENT_CANCELLED": { _ in .init(zh: "活动已取消", en: "This event was cancelled") },
        "EVENT_ENDED": { _ in .init(zh: "活动已结束", en: "This event has ended") },
        "RESPONSE_INVALID": { _ in .init(zh: "请选择去、感兴趣或下次吧", en: "Choose Going, Interested or Can't go") },
        "GUESTS_HIDDEN": { _ in .init(zh: "回复后才能看到谁会去", en: "Reply to see who's going") },
        "LINK_NOT_FOUND": { _ in .init(zh: "邀请链接已失效", en: "This invite link no longer works") },
        "LINK_CHANGED": { _ in .init(zh: "链接刚刚更新，请重试", en: "The link just changed. Try again") },
        "LOGIN_REQUIRED": { _ in .init(zh: "请打开 App 登录后回复", en: "Open the app and sign in to reply") },
        "NAME_INVALID": { _ in .init(zh: "名字需为 1–32 个字", en: "Names must be 1–32 characters") },
        "NAME_REJECTED": { _ in .init(zh: "这个名字不能使用", en: "That name can't be used") },
        "CONTACT_TYPE_INVALID": { _ in .init(zh: "请填写手机号或邮箱", en: "Enter a phone number or email") },
        "CONTACT_INVALID": { _ in .init(zh: "联系方式格式不对", en: "That contact doesn't look right") },
        "WALL_HIDDEN": { _ in .init(zh: "到场的人和成员才能看照片墙", en: "Only attendees and members can see the photo wall") },
        "UPLOAD_CLOSED": { _ in .init(zh: "照片上传已关闭", en: "Photo uploads are closed") },
        "MEDIA_REQUIRED": { _ in .init(zh: "请先选择照片", en: "Choose a photo first") },
        "MEDIA_NOT_OWNED": { _ in .init(zh: "只能上传自己的照片", en: "You can only post your own photos") },
        "MEDIA_TYPE": { _ in .init(zh: "只支持图片", en: "Only images are supported") },
        "MEDIA_REJECTED": { _ in .init(zh: "照片未通过审核", en: "This photo didn't pass review") },
        "PHOTO_LIMIT": { _ in .init(zh: "每场最多上传 20 张", en: "Up to 20 photos per event") },
        "PHOTO_ALREADY_POSTED": { _ in .init(zh: "这张照片已经在墙上了", en: "This photo is already on the wall") },
        "PHOTO_NOT_FOUND": { _ in .init(zh: "照片不存在", en: "Photo not found") },
        "NOT_ALLOWED": { _ in .init(zh: "没有权限操作", en: "You can't do that") },
        "PHOTO_NOT_VISIBLE": { _ in .init(zh: "照片已移除", en: "This photo was removed") },
        // Calendar feed
        "CLUB_NOT_FOUND": { _ in .init(zh: "俱乐部不存在", en: "Club not found") },
        "CLUB_INVALID": { _ in .init(zh: "俱乐部参数有误", en: "Invalid club") },
        "FEED_CHANGED": { _ in .init(zh: "订阅刚刚更新，请重试", en: "The subscription just changed. Try again") },
        "FEED_NOT_FOUND": { _ in .init(zh: "订阅已失效", en: "This subscription no longer works") },
        "RANGE_INVALID": { _ in .init(zh: "时间范围有误", en: "Invalid range") },
        // Meetup check-in
        "CHECKIN_NOT_CLUB_EVENT": { _ in .init(zh: "这不是俱乐部活动", en: "This isn't a club event") },
        "CHECKIN_EVENT_UNAVAILABLE": { _ in .init(zh: "活动暂不可签到", en: "Check-in isn't available for this event") },
        "CHECKIN_NOT_ELIGIBLE": { _ in .init(zh: "报名本场后才能签到", en: "Register for this event to check in") },
        "CHECKIN_TIME_NOT_CONFIGURED": { _ in .init(zh: "活动时间未设置", en: "The event time isn't set") },
        "CHECKIN_TOO_EARLY": { facts in
            guard let opensAt = facts?.opensAt, let time = ClubLoopTime.clock(opensAt) else {
                return ClubLoopMessage(zh: "还没到签到时间", en: "Check-in isn't open yet")
            }
            return ClubLoopMessage(zh: "\(time) 开放签到", en: "Check-in opens at \(time)")
        },
        "CHECKIN_CLOSED": { _ in .init(zh: "签到已结束", en: "Check-in has closed") },
        "CHECKIN_COORD_SYSTEM_UNSUPPORTED": { _ in .init(zh: "定位格式不支持", en: "Unsupported location format") },
        "CHECKIN_LOCATION_INVALID": { _ in .init(zh: "没有拿到有效定位", en: "Couldn't get a valid location") },
        "CHECKIN_LOCATION_INACCURATE": { _ in .init(zh: "定位不够准，请到开阔处再试", en: "Location isn't precise enough. Try somewhere open") },
        "CHECKIN_MEETING_POINT_MISSING": { _ in .init(zh: "活动没有设置集合点", en: "This event has no meeting point") },
        "CHECKIN_TOO_FAR": { facts in
            guard let meters = facts?.distanceM else { return ClubLoopMessage(zh: "离集合点太远", en: "Too far from the meeting point") }
            let text = ClubLoopDistance.text(meters)
            return ClubLoopMessage(zh: "距集合点 \(text.zh)", en: "\(text.en) from the meeting point")
        },
        "CHECKIN_NOT_RECORDED": { _ in .init(zh: "签到未完成，请重试", en: "Check-in didn't go through. Try again") },
        "CHECKIN_CODE_INVALID": { _ in .init(zh: "团码不对或已过期", en: "That group code is wrong or expired") },
        "CHECKIN_LEADER_ONLY": { _ in .init(zh: "仅领队可查看", en: "For the event lead only") },
        // Pick-up teams
        "RECRUIT_CLOSED": { _ in .init(zh: "已开场，招募已关闭", en: "Recruiting closed when the game started") },
        "TICKET_REQUIRED": { _ in .init(zh: "持本场票才能组队", en: "You need a ticket for this game") },
        "ALREADY_IN_GAME_TEAM": { _ in .init(zh: "你在这一场已经有队伍了", en: "You're already on a team for this game") },
        "TEAM_CLOSED": { _ in .init(zh: "队伍已结束", en: "This team has closed") },
        "VERIFICATION_REQUIRED": { _ in .init(zh: "完成身份验证后才能加入陌生队伍；朋友可用加入码", en: "Verify your identity to join strangers; friends can use a join code") },
        "TEAM_UNDER_REVIEW": { _ in .init(zh: "队伍正在审核中", en: "This team is under review") },
        "TEAM_FULL": { _ in .init(zh: "队伍已满", en: "This team is full") },
        "PICKUP_MODE_FIXED": { _ in .init(zh: "找队友队伍不能改成普通队伍", en: "A pick-up team can't be changed to a regular team") },
        "INVITE_EXPIRED": { _ in .init(zh: "加入码已过期", en: "This join code has expired") }
    ]
}

public enum ClubLoopTime {
    private static let iso: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    private static let isoFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    public static func parse(_ raw: String) -> Date? { iso.date(from: raw) ?? isoFraction.date(from: raw) }

    public static func date(epochMs: Int64) -> Date { Date(timeIntervalSince1970: TimeInterval(epochMs) / 1000) }

    /// "HH:mm" in `zone` (the device zone by default).
    public static func clock(_ raw: String) -> String? { clock(raw, zone: .current) }

    public static func clock(_ raw: String, zone: TimeZone) -> String? {
        guard let date = parse(raw) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = zone
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }
}

public enum ClubLoopDistance {
    /// "37 米" / "37 m", "1.2 公里" / "1.2 km".
    public static func text(_ meters: Int) -> ClubLoopMessage {
        guard meters >= 1000 else { return .init(zh: "\(meters) 米", en: "\(meters) m") }
        let km = String(format: "%.1f", Double(meters) / 1000)
        return .init(zh: "\(km) 公里", en: "\(km) km")
    }
}

/// AjaxResult envelope: `{"code":200,"msg":"…","data":{…}}`; errors carry the HTTP-like `code`.
public enum ClubLoopEnvelope {
    public static func decode<T: Decodable>(_ type: T.Type, data: Data, httpStatus: Int) throws -> T {
        if httpStatus == 401 { throw ClubLoopFailure.signedOut }
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            if httpStatus == 200 { throw ClubLoopFailure.malformed }
            throw ClubLoopFailure.rejected(status: httpStatus, reason: nil, message: nil, facts: nil)
        }
        let code = (root["code"] as? NSNumber).flatMap { CFGetTypeID($0) == CFBooleanGetTypeID() ? nil : $0.intValue }
        let payload = root["data"]
        if code == 200 && (200..<300).contains(httpStatus) {
            guard let payload, !(payload is NSNull), JSONSerialization.isValidJSONObject(payload),
                  let bytes = try? JSONSerialization.data(withJSONObject: payload),
                  let value = try? JSONDecoder().decode(T.self, from: bytes) else { throw ClubLoopFailure.malformed }
            return value
        }
        let status = code ?? httpStatus
        if status == 401 { throw ClubLoopFailure.signedOut }
        let fields = payload as? [String: Any] ?? [:]
        let reason = (fields["reason"] as? String) ?? (fields["errorCode"] as? String) ?? (root["errorCode"] as? String)
        let message = root["msg"] as? String
        throw ClubLoopFailure.rejected(status: status, reason: reason, message: message, facts: facts(fields))
    }

    static func facts(_ fields: [String: Any]) -> ClubCheckinRefusalFacts? {
        func int(_ key: String) -> Int? { (fields[key] as? NSNumber).map(\.intValue) }
        let facts = ClubCheckinRefusalFacts(opensAt: fields["opensAt"] as? String,
                                            opensAtMs: (fields["opensAtMs"] as? NSNumber).map(\.int64Value),
                                            distanceM: int("distanceM"), radiusM: int("radiusM"))
        return facts == ClubCheckinRefusalFacts() ? nil : facts
    }

    /// The switch-off answer: `404` without a reason code ("…暂未开放").
    public static func isSwitchOff(_ failure: ClubLoopFailure) -> Bool {
        if case .rejected(404, nil, _, _) = failure { return true }
        return false
    }
}

/// Club-loop API client. Every call checks its server switch first and sends nothing while it is off; the China
/// production host is refused until these routes are on the reviewed list, so only the TEST backend is reached.
@MainActor public final class ClubLoopClient {
    public typealias FeatureCheck = @MainActor (ClubLoopFeature) async -> Bool

    private let configuration: APIConfiguration?
    private let transport: HTTPTransport?
    private let token: @MainActor () -> String?
    private let features: FeatureCheck
    /// Pick-up join request ids, kept per team until the server answers, so a retry after an unknown outcome is
    /// recognised by the server instead of counted twice.
    private var pendingJoinIDs: [Int: String] = [:]
    private var inFlight: [String: Task<Any, Error>] = [:]

    public init(configuration: APIConfiguration?, transport: HTTPTransport?, token: @escaping @MainActor () -> String?,
                features: @escaping FeatureCheck) {
        self.configuration = configuration; self.transport = transport; self.token = token; self.features = features
    }

    // MARK: RSVP (#418)

    public func reply(activityID: Int, response: ClubRsvpResponse, shareToken: String? = nil) async throws -> ClubRsvpSummary {
        var body: [String: Any] = ["activityId": activityID, "response": response.rawValue]
        if let shareToken, ClubEventInviteLink.isToken(shareToken) { body["shareToken"] = shareToken }
        return try await write(.clubRsvp, "api/club/event/rsvp", body, as: ClubRsvpSummary.self)
    }

    public func rsvpSummary(activityID: Int) async throws -> ClubRsvpSummary {
        try await read(.clubRsvp, "api/club/event/rsvp/summary", ["activityId": activityID], as: ClubRsvpSummary.self)
    }

    public func guests(activityID: Int, response: ClubRsvpResponse, beforeID: Int? = nil) async throws -> ClubRsvpGuestPage {
        var body: [String: Any] = ["activityId": activityID, "response": response.rawValue]
        if let beforeID { body["beforeId"] = beforeID }
        return try await read(.clubRsvp, "api/club/event/rsvp/guests", body, as: ClubRsvpGuestPage.self)
    }

    public func shareLink(activityID: Int, rotate: Bool = false) async throws -> ClubEventShareLink {
        try await write(.clubRsvp, "api/club/event/share-link", ["activityId": activityID, "rotate": rotate], as: ClubEventShareLink.self)
    }

    public func invite(token inviteToken: String) async throws -> ClubEventInvite {
        guard ClubEventInviteLink.isToken(inviteToken) else { throw ClubLoopFailure.invalidInput("token") }
        return try await send(.clubRsvp, "api/club/event/invite/\(inviteToken)", nil, write: false, signedIn: false,
                              as: ClubEventInvite.self)
    }

    public func inviteReply(token inviteToken: String, response: ClubRsvpResponse, name: String,
                            contactType: ClubGuestContactType, contact: String) async throws -> ClubInviteRsvpResult {
        guard ClubEventInviteLink.isToken(inviteToken) else { throw ClubLoopFailure.invalidInput("token") }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...32).contains(trimmed.count) else { throw ClubLoopFailure.invalidInput("name") }
        guard let normalized = Self.normalizedContact(contact, type: contactType) else { throw ClubLoopFailure.invalidInput("contact") }
        let body: [String: Any] = ["response": response.rawValue, "name": trimmed, "contactType": contactType.rawValue,
                                   "contact": normalized]
        return try await send(.clubRsvp, "api/club/event/invite/\(inviteToken)/rsvp", body, write: true, signedIn: false,
                              as: ClubInviteRsvpResult.self)
    }

    /// The server's own normalisation (spaces, dashes and brackets out; `+?[0-9]{6,20}`; emails lowercased).
    public static func normalizedContact(_ raw: String, type: ClubGuestContactType) -> String? {
        switch type {
        case .phone:
            let phone = raw.filter { !" -()（）".contains($0) }
            let digits = phone.hasPrefix("+") ? phone.dropFirst() : Substring(phone)
            guard (6...20).contains(digits.count), digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            return phone
        case .email:
            let email = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let parts = email.split(separator: "@", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."), !email.contains(" ") else { return nil }
            return email
        }
    }

    public func photos(activityID: Int, beforeID: Int? = nil) async throws -> ClubEventPhotoPage {
        var body: [String: Any] = ["activityId": activityID]
        if let beforeID { body["beforeId"] = beforeID }
        return try await read(.clubRsvp, "api/club/event/photos", body, as: ClubEventPhotoPage.self)
    }

    public func addPhoto(activityID: Int, mediaAssetID: Int) async throws -> ClubEventPhotoAdded {
        try await write(.clubRsvp, "api/club/event/photos/add", ["activityId": activityID, "mediaAssetId": mediaAssetID],
                        as: ClubEventPhotoAdded.self)
    }

    public func removePhoto(photoID: Int) async throws -> ClubEventPhotoRemoved {
        try await write(.clubRsvp, "api/club/event/photos/remove", ["photoId": photoID], as: ClubEventPhotoRemoved.self)
    }

    // MARK: Calendar (#428)

    /// `clubID` nil = all my clubs.
    public func subscribeCalendar(clubID: Int?, rotate: Bool = false) async throws -> ClubCalendarFeedState {
        try await write(.clubCalendarFeed, "api/club/calendar/feed/subscribe", Self.clubBody(clubID, ["rotate": rotate]),
                        as: ClubCalendarFeedState.self)
    }

    public func calendarStatus(clubID: Int?) async throws -> ClubCalendarFeedState {
        try await read(.clubCalendarFeed, "api/club/calendar/feed/status", Self.clubBody(clubID), as: ClubCalendarFeedState.self)
    }

    public func revokeCalendar(clubID: Int?) async throws -> ClubCalendarFeedRevoke {
        try await write(.clubCalendarFeed, "api/club/calendar/feed/revoke", Self.clubBody(clubID), as: ClubCalendarFeedRevoke.self)
    }

    public func calendarEvents(clubID: Int?, range: ClubCalendarRange, limit: Int = 20) async throws -> ClubCalendarEvents {
        let body = Self.clubBody(clubID, ["range": range.rawValue, "limit": min(max(limit, 1), 50)])
        return try await read(.clubCalendarFeed, "api/club/calendar/events", body, as: ClubCalendarEvents.self)
    }

    /// The subscription URLs for a feed this call just issued. A repeat subscribe returns no token, so the
    /// subscription is rotated to show the link again (the old URL stops working, as the contract says).
    public func calendarSubscriptionURLs(clubID: Int?) async throws -> ClubCalendarSubscriptionURLs {
        guard let base = configuration?.baseURL else { throw ClubLoopFailure.notConfigured }
        var state = try await subscribeCalendar(clubID: clubID)
        if state.path == nil { state = try await subscribeCalendar(clubID: clubID, rotate: true) }
        guard let path = state.path, let urls = ClubCalendarSubscriptionURLs.make(apiBase: base, path: path) else {
            throw ClubLoopFailure.malformed
        }
        return urls
    }

    // MARK: Meetup check-in (#426)

    public func checkIn(activityID: Int, latitude: Double, longitude: Double, coordSystem: ClubCheckinCoordSystem,
                        accuracyMeters: Double?) async throws -> ClubCheckinResult {
        guard latitude.isFinite, longitude.isFinite, (-90...90).contains(latitude), (-180...180).contains(longitude) else {
            throw ClubLoopFailure.invalidInput("location")
        }
        var body: [String: Any] = ["activityId": activityID, "lat": latitude, "lng": longitude, "coordSystem": coordSystem.rawValue]
        if let accuracyMeters {
            guard let reported = ClubCheckinPolicy.reportedAccuracy(accuracyMeters) else { throw ClubLoopFailure.invalidInput("accuracy") }
            guard Double(reported) <= ClubCheckinPolicy.maxAccuracyM else {
                throw ClubLoopFailure.rejected(status: 400, reason: "CHECKIN_LOCATION_INACCURATE", message: nil, facts: nil)
            }
            body["accuracyM"] = reported
        }
        return try await write(.clubMeetupCheckin, "api/club/lead/checkin", body, as: ClubCheckinResult.self)
    }

    public func checkIn(activityID: Int, groupCode: String) async throws -> ClubCheckinResult {
        guard let code = ClubCheckinPolicy.normalizedGroupCode(groupCode) else { throw ClubLoopFailure.invalidInput("code") }
        return try await write(.clubMeetupCheckin, "api/club/lead/checkin/code", ["activityId": activityID, "code": code],
                               as: ClubCheckinResult.self)
    }

    /// `issueCode: true` replaces the event's group code; the plain code comes back this once.
    public func leaderView(activityID: Int, issueCode: Bool = false) async throws -> ClubCheckinLeaderView {
        let body: [String: Any] = ["activityId": activityID, "issueCode": issueCode]
        if issueCode {
            return try await write(.clubMeetupCheckin, "api/club/lead/checkin/leader", body, as: ClubCheckinLeaderView.self)
        }
        return try await read(.clubMeetupCheckin, "api/club/lead/checkin/leader", body, as: ClubCheckinLeaderView.self)
    }

    public func myMedals() async throws -> ClubMedalsMine {
        try await read(.clubMeetupCheckin, "api/club/lead/medals/my", [:], as: ClubMedalsMine.self)
    }

    // MARK: Local Legend (#422)

    public func legendPlace(_ type: LocalLegendPlaceType, id: Int) async throws -> LocalLegendPlace {
        try await read(.localLegend, "api/legend/place", ["placeType": type.rawValue, "placeId": id], as: LocalLegendPlace.self)
    }

    public func legendRow(_ type: LocalLegendPlaceType, id: Int) async throws -> LocalLegendRow {
        try await read(.localLegend, "api/legend/row", ["placeType": type.rawValue, "placeId": id], as: LocalLegendRow.self)
    }

    public func legendOptOut() async throws -> LocalLegendOptState {
        try await write(.localLegend, "api/legend/opt-out", [:], as: LocalLegendOptState.self)
    }

    public func legendOptIn() async throws -> LocalLegendOptState {
        try await write(.localLegend, "api/legend/opt-in", [:], as: LocalLegendOptState.self)
    }

    public func saveLegendPerk(_ type: LocalLegendPlaceType, id: Int, text: String, monthlyLimit: Int?) async throws -> LocalLegendPerkSaved {
        guard let trimmed = LocalLegendPerkRule.trimmedText(text) else { throw ClubLoopFailure.invalidInput("text") }
        var body: [String: Any] = ["placeType": type.rawValue, "placeId": id, "text": trimmed]
        if let monthlyLimit {
            guard LocalLegendPerkRule.monthlyLimitRange.contains(monthlyLimit) else { throw ClubLoopFailure.invalidInput("monthlyLimit") }
            body["monthlyLimit"] = monthlyLimit
        }
        return try await write(.localLegend, "api/legend/perk/save", body, as: LocalLegendPerkSaved.self)
    }

    public func removeLegendPerk(_ type: LocalLegendPlaceType, id: Int) async throws -> LocalLegendPerkRemoved {
        try await write(.localLegend, "api/legend/perk/remove", ["placeType": type.rawValue, "placeId": id], as: LocalLegendPerkRemoved.self)
    }

    // MARK: Pick-up teams (#419)

    public func pickupTeams(activityID: Int) async throws -> PickupTeamList {
        try await read(.pickupTeams, "api/team/pickup/list", ["activityId": activityID], as: PickupTeamList.self)
    }

    public func createPickupTeam(activityID: Int, maxMembers: Int?, title: String?) async throws -> PickupTeamCreated {
        var body: [String: Any] = ["activityId": activityID]
        if let maxMembers {
            guard PickupTeamRule.memberRange.contains(maxMembers) else { throw ClubLoopFailure.invalidInput("maxMembers") }
            body["maxMembers"] = maxMembers
        }
        if let title = title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            guard title.count <= PickupTeamRule.titleMaxLength else { throw ClubLoopFailure.invalidInput("title") }
            body["title"] = title
        }
        return try await write(.pickupTeams, "api/team/pickup/create", body, as: PickupTeamCreated.self)
    }

    public func joinPickupTeam(teamID: Int) async throws -> PickupTeamJoined {
        let requestID = pendingJoinIDs[teamID] ?? PickupRequestID.make()
        pendingJoinIDs[teamID] = requestID
        do {
            let joined = try await write(.pickupTeams, "api/team/pickup/join", ["teamId": teamID, "requestId": requestID],
                                         as: PickupTeamJoined.self)
            pendingJoinIDs[teamID] = nil
            return joined
        } catch ClubLoopFailure.unknown {
            throw ClubLoopFailure.unknown
        } catch {
            pendingJoinIDs[teamID] = nil
            throw error
        }
    }

    // MARK: transport

    private static func clubBody(_ clubID: Int?, _ extra: [String: Any] = [:]) -> [String: Any] {
        var body = extra
        if let clubID { body["clubId"] = clubID }
        return body
    }

    private func read<T: Decodable>(_ feature: ClubLoopFeature, _ path: String, _ body: [String: Any], as type: T.Type) async throws -> T {
        try await send(feature, path, body, write: false, signedIn: true, as: type)
    }

    /// Identical writes in flight share one request, so a double tap sends once.
    private func write<T: Decodable>(_ feature: ClubLoopFeature, _ path: String, _ body: [String: Any], as type: T.Type) async throws -> T {
        let key = path + "|" + Self.canonical(body)
        if let running = inFlight[key] {
            guard let value = try await running.value as? T else { throw ClubLoopFailure.malformed }
            return value
        }
        let task = Task<Any, Error> { @MainActor in try await self.send(feature, path, body, write: true, signedIn: true, as: type) }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        guard let value = try await task.value as? T else { throw ClubLoopFailure.malformed }
        return value
    }

    private func send<T: Decodable>(_ feature: ClubLoopFeature, _ path: String, _ body: [String: Any]?, write: Bool,
                                    signedIn: Bool, as type: T.Type) async throws -> T {
        guard let configuration, let transport else { throw ClubLoopFailure.notConfigured }
        guard await features(feature) else { throw ClubLoopFailure.featureOff(feature) }
        let url = configuration.baseURL.appendingPathComponent(path)
        if ChinaReviewedRouteCapability.targetsChinaProduction(url) && !ChinaReviewedRouteCapability.admitsChinaProductionCall(url) {
            throw ClubLoopFailure.productionRefused
        }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if signedIn {
            guard let captured = token(), AuthRequestBuilder.isValidToken(captured) else { throw ClubLoopFailure.signedOut }
            request.setValue(captured, forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        } else {
            request.httpMethod = "GET"
        }
        let reply: (Data, Int)
        do {
            reply = try await transport.send(request)
        } catch {
            throw write ? ClubLoopFailure.unknown : ClubLoopFailure.offline
        }
        let (data, status) = reply
        if write && (status >= 500 || status == 0) && (try? JSONSerialization.jsonObject(with: data)) == nil {
            throw ClubLoopFailure.unknown
        }
        do {
            return try ClubLoopEnvelope.decode(type, data: data, httpStatus: status)
        } catch let failure as ClubLoopFailure {
            if ClubLoopEnvelope.isSwitchOff(failure) { throw ClubLoopFailure.featureOff(feature) }
            throw failure
        }
    }

    private static func canonical(_ body: [String: Any]) -> String {
        (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}
