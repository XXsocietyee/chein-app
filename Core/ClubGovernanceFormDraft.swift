import Foundation

/// Local-only forms. Wire-only review anchors are immutable and cannot be edited.
public struct ClubGovernanceFormDraft {
    public let operation: ClubGovernanceMutation
    public let scope: ClubGovernanceScope
    public private(set) var anchors: [String: ClubGovernanceValue]
    public var text: [String: String] = [:] { didSet { if text != oldValue { requestID = "club-native-" + UUID().uuidString } } }
    public var flags: [String: Bool] = [:] { didSet { if flags != oldValue { requestID = "club-native-" + UUID().uuidString } } }
    public private(set) var requestID = "club-native-" + UUID().uuidString
    /// Explicit "owner (default)" lead choice for a new series; sent as null, which the server resolves to the owner.
    public static let ownerDefaultLead = "OWNER_DEFAULT"
    public init(operation: ClubGovernanceMutation, scope: ClubGovernanceScope, seed: [String: ClubGovernanceValue] = [:]) {
        self.operation = operation; self.scope = scope
        let anchorKeys: [String]
        switch operation {
        case .ban, .transferOwner: anchorKeys = ["targetMemberId"]
        case .unban: anchorKeys = ["banId", "version"]
        case .revokeRole: anchorKeys = ["assignmentId", "version"]
        case .correctAttendance: anchorKeys = ["expectedVersion", "arrived"]
        case .endTopic: anchorKeys = ["cancellationEpoch"]
        default: anchorKeys = []
        }
        anchors = seed.filter { anchorKeys.contains($0.key) }
        // CLB-r11-topic-detail-01 (MP utils/topic-cancellation-intent.js:2-8): the epoch goes out as its decimal string.
        if operation == .endTopic, let epoch = anchors["cancellationEpoch"]?.text { anchors["cancellationEpoch"] = .string(epoch) }
        switch operation {
        case .hostApply:
            for key in ["leaderName", "phone", "identity", "coFounders", "maxEventSize", "avgEventSize", "certImages"] { text[key] = "" }
            // MP club/apply/index.js:43 starts with experience: '' — the host must pick one (step-2 gate, 请选择你带过多少场).
            text["experience"] = ""
            for key in ["canDesignRoute", "canDesignTask", "canNpc", "canMerchantCoop", "hasGuideCert"] { flags[key] = false }
        case .saveCustomer:
            text["remark"] = seed["remark"]?.string ?? ""
            text["tags"] = (seed["tags"]?.array ?? []).compactMap { $0.string ?? $0["name"].string }.joined(separator: ",")
        case .createSeries, .updateSeries:
            text = ["recurrenceType": seed["recurrenceType"]?.string ?? "ONCE", "startDate": "", "startTime": operation == .createSeries ? "09:00" : "", "occurrenceCount": operation == .createSeries ? "4" : "1", "customDates": (seed["futureDates"]?.array ?? []).compactMap(\.string).joined(separator: ","), "capacity": seed["defaultCapacity"]?.text ?? "", "defaultLeadMemberId": seed["defaultLeadMemberId"]?.text ?? "", "offerMinutes": seed["offerMinutes"]?.text ?? "1440"]
            // Mini create defaults: waitlist on; WEEKLY count 4 (ONCE still sends 1).
            flags["waitlistEnabled"] = seed["waitlistEnabled"]?.bool ?? (operation == .createSeries)
            if operation == .updateSeries {
                anchors["expectedVersion"] = seed["version"]
                // BK-SCHEDULE: absent, mixed or invalid readback is unknown, never a create default.
                if let time = seed["startTime"]?.string, ClubSeriesScheduleDraft.parseTime(time) != nil {
                    text["startTime"] = time
                }
            }
        case .ban:
            // CLB-governance-01: the 对成员执行 card picks 期限 before the form (MP governance wxml:101-105).
            // Only a listed choice is kept; anything else falls back to the default. `banDays` is never an anchor.
            let picked = seed["banDays"]?.string.flatMap { Int($0) }.flatMap { Self.banDayChoices.contains($0) ? $0 : nil }
            text = ["reason": "", "banDays": String(picked ?? Self.defaultBanDays)]
        case .unban, .transferOwner, .cancelOccurrence, .appeal: text["reason"] = ""
        case .revokeRole: text["reason"] = Self.revokeRoleReason
        // arrived is the roster row's immutable anchor; there is no default-false toggle.
        case .correctAttendance: text["reason"] = ""
        case .report:
            if seed["targetType"] != nil || seed["targetId"] != nil {
                // A contextual entry freezes its exact target. Incomplete or
                // malformed seeds fail command validation; never fall back to CLUB.
                anchors = seed.filter { ["targetType", "targetId"].contains($0.key) }
                text = ["reason": ""]
            } else {
                text = ["targetType": "CLUB", "targetId": scope.clubID.map(String.init) ?? "", "reason": ""]
            }
        case .assignRole:
            text = ["targetMemberId": "", "roleCode": scope.activityID == nil ? "CLUB_OPERATOR" : "EVENT_CHECKIN"]
            if scope.activityID != nil { flags["customerPhoneVisible"] = false }
        case .sendNotification: text = ["audienceType": scope.activityID == nil ? "ALL_MEMBERS" : "REGISTERED", "title": "", "content": ""]
        case .saveTopicSettings: for key in ["coopOpen", "pinned", "memberOnly"] { flags[key] = seed[key]?.bool ?? false }
        case .chapterRecruit: flags["enabled"] = false
        case .reportHours: text = ["hourKind": "PREP", "actualHours": ""]
        case .submitEvidence: text = ["dimension": "DELIVERY_SAFETY", "evidenceHash": ""]
        case .dissolve: flags = ["dissolveConfirmed": false, "memberConsequencesConfirmed": false]
        default: break
        }
    }
    /// Mini-program parity: a club ban sends `durationDays` 7/30/90. The server clock owns the expiry.
    public static let banDayChoices = [7, 30, 90]
    public static let defaultBanDays = 30
    public static let revokeRoleReason = "主理人在角色管理页撤销"
    public func choices(_ key: String) -> [String]? {
        switch key {
        case "banDays": return Self.banDayChoices.map(String.init)
        case "experience": return ["没有经验", "1-5场", "5-20场", "20场以上"]
        case "recurrenceType": return ["ONCE", "WEEKLY", "CUSTOM_DATES"]
        case "targetType": return ["CLUB", "ACTIVITY", "MEMBER"]
        case "roleCode": return scope.activityID == nil ? ClubGovernancePermissions.assignableClubRoles : ClubGovernancePermissions.assignableEventRoles
        case "audienceType": return scope.activityID == nil ? ["ALL_MEMBERS", "ADMINS", "INACTIVE"] : ["ALL_MEMBERS", "ADMINS", "REGISTERED", "WAITLIST", "NO_SHOW", "INACTIVE"]
        case "hourKind": return ["PREP", "CONTENT", "ONSITE", "REVIEW"]
        case "dimension": return ["DELIVERY_SAFETY", "PLAYER_EXPERIENCE", "CONTENT_REPORT"]
        default: return nil
        }
    }
    /// The role picker writes the chosen member and role into this draft together.
    public mutating func applyClubRolePicker(memberID: String, roleCode: String) {
        text["targetMemberId"] = memberID.trimmingCharacters(in: .whitespacesAndNewlines)
        text["roleCode"] = roleCode.trimmingCharacters(in: .whitespacesAndNewlines)
        // CLB-roles-01: 可见客户手机号 is offered only for the 本场核销 delegate, default off.
        if text["roleCode"] == "EVENT_CHECKIN" { if flags["customerPhoneVisible"] == nil { flags["customerPhoneVisible"] = false } }
        else if flags["customerPhoneVisible"] != nil { flags.removeValue(forKey: "customerPhoneVisible") }
    }
    public func command(now: Date = Date()) throws -> ClubGovernanceCommand {
        var values = anchors
        let integers = Set(["maxEventSize", "avgEventSize", "occurrenceCount", "capacity", "defaultLeadMemberId", "offerMinutes", "targetMemberId", "targetId"])
        let nullable = Set(["maxEventSize", "avgEventSize", "capacity"])
        for (key, raw) in text {
            // A later caller must not override a contextual report's anchors by
            // inserting a second editable field into the public draft dictionary.
            guard operation != .report || anchors[key] == nil else { throw ClubGovernanceFailure.invalidRequest }
            let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if operation == .createSeries, key == "defaultLeadMemberId", value == Self.ownerDefaultLead { values[key] = .null; continue }
            if integers.contains(key) {
                if nullable.contains(key), value.isEmpty { values[key] = .null }
                else { guard let number = Int(value) else { throw ClubGovernanceFailure.invalidRequest }; values[key] = .integer(number) }
            } else if ["tags", "customDates"].contains(key) {
                var seen = Set<String>()
                values[key] = .array(value.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && seen.insert($0).inserted }.map(ClubGovernanceValue.string))
            } else if key == "actualHours" { guard let number = Double(value), number.isFinite else { throw ClubGovernanceFailure.invalidRequest }; values[key] = .decimal(number) }
            else { values[key] = .string(key == "evidenceHash" ? value.lowercased() : value) }
        }
        // Wire anchors (e.g. a roster-derived `arrived`) are immutable; a draft flag never replaces one.
        for (key, flag) in flags where anchors[key] == nil { values[key] = operation == .hostApply || key == "enabled" ? .integer(flag ? 1 : 0) : .bool(flag) }
        // MP roles/index.js:405 sends the flag only when it is on.
        if operation == .assignRole, values["customerPhoneVisible"] != .bool(true) || text["roleCode"] != "EVENT_CHECKIN" { values.removeValue(forKey: "customerPhoneVisible") }
        if operation == .hostApply { values["hasExperience"] = .integer(text["experience"] == "没有经验" ? 0 : 1) }
        if [.createSeries, .updateSeries].contains(operation) {
            if text["recurrenceType"] != "CUSTOM_DATES" { values["customDates"] = .null }
            if text["recurrenceType"] == "ONCE" { values["occurrenceCount"] = .integer(1) }
        }
        if operation == .ban, values["banDays"] != nil {
            guard let raw = values.removeValue(forKey: "banDays")?.string, let days = Int(raw), Self.banDayChoices.contains(days) else { throw ClubGovernanceFailure.invalidRequest }
            values["durationDays"] = .integer(days)
        }
        if [.saveCustomer, .createSeries, .cancelOccurrence, .correctAttendance, .ban, .unban, .transferOwner, .report, .appeal, .assignRole, .revokeRole, .sendNotification].contains(operation) { values["requestId"] = .string(requestID) }
        return try ClubGovernanceCommand(operation: operation, scope: scope, values: values, now: now)
    }
}
