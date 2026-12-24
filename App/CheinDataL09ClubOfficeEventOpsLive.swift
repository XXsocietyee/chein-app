import CheinRoute
import Foundation
import L09ClubOffice

/// Live `club-event-ops` (活动运营) for lane L09ClubOffice: the same reads, in the same order, as the old
/// `ClubOpsEventView` hub (`session.clubGovernanceAccess`): `.access` → `ClubOpsEventAccess`, then `.eventTopics`
/// (`ClubOpsEventTopicNames.facts`) and `.series` (`ClubOpsEventSeriesList`) for a manager, and for one session
/// `.occurrenceStatus` (`ClubOpsEventCancellation`) and `.roster` for a check-in role, plus `.members` for the leader
/// choice. Writes copy `l09GovernanceSend`: `ClubGovernanceCommand` → `canDispatch` → `prepare` → `confirm`.
extension L09ClubOfficeLive: L09EventOpsData {
    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub> {
        let activity: Int? = (activityID ?? 0) > 0 ? activityID : nil
        let accessScope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, activityID: activity)
        let eventScope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, activityID: activity)
        let clubScope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID)
        let model: ClubOpsEventAccess
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.access, scope: accessScope)
            guard snapshot.operation == .access, let permissions = snapshot.permissions else {
                return .failed(message: "")
            }
            model = ClubOpsEventAccess(permissions: permissions, scope: eventScope)
        } catch {
            return Self.l09GovernanceFailure(error)
        }
        guard model.permitted else { return .failed(message: L09LoadMessage.noPermission) }

        var topics: [L09EventTopic]? = nil
        var series: [L09EventSeries]? = nil
        var leads: [L09EventLead] = []
        if model.canManage {
            let topicSnapshot: ClubGovernanceSnapshot? = try? await l09GovernanceRead(.eventTopics, scope: clubScope)
            let facts: [ClubOpsEventTopicFact] = ClubOpsEventTopicNames.facts(topicSnapshot, clubID: clubID)
            if topicSnapshot != nil {
                topics = facts.map { (fact: ClubOpsEventTopicFact) -> L09EventTopic in Self.l09Topic(fact) }
            }
            if let seriesSnapshot = try? await l09GovernanceRead(.series, scope: clubScope) {
                let value: ClubGovernanceValue = seriesSnapshot.value
                let list: [ClubGovernanceValue] = value.array ?? value["rows"].array ?? value["items"].array ?? []
                var names: [Int: String] = [:]
                for fact in facts {
                    if let name = fact.name { names[fact.id] = name }
                }
                let rows: [ClubOpsEventSeriesRow] = ClubOpsEventSeriesList(value: .array(list), topicNames: names).rows
                var raw: [Int: ClubGovernanceValue] = [:]
                for item in list {
                    if let id = item["id"].int, raw[id] == nil { raw[id] = item }
                }
                series = rows.map { (row: ClubOpsEventSeriesRow) -> L09EventSeries in
                    let source: ClubGovernanceValue = raw[row.id] ?? .null
                    return L09EventSeries(id: row.id, topicID: row.topicID, topicName: row.topicName,
                                          recurrence: row.recurrence, waitlistEnabled: row.waitlistEnabled,
                                          version: Self.l09Version(source["version"]),
                                          leadMemberID: source["defaultLeadMemberId"].int,
                                          capacity: source["defaultCapacity"].int,
                                          offerMinutes: source["offerMinutes"].int)
                }
            }
            // 默认负责人: the club's members; a failed read keeps only the owner default.
            if let members = try? await l09GovernanceRead(.members, scope: clubScope) {
                var seen: Set<Int> = []
                for row in members.value.array ?? [] {
                    guard let id = row["memberId"].int, id > 0, seen.insert(id).inserted else { continue }
                    leads.append(L09EventLead(id: id, name: Self.l09Nonempty(row["nickname"])))
                }
            }
        }

        var cancelled: Bool = false
        var cancelReason: String? = nil
        var roster: L09EventRoster? = nil
        var rosterFailed: Bool = false
        if let activity {
            if model.canManage, let status = try? await l09GovernanceRead(.occurrenceStatus, scope: eventScope) {
                if case .cancelled(let reason)? = ClubOpsEventCancellation.state(status.value, activityID: activity) {
                    cancelled = true
                    cancelReason = reason
                }
            }
            if model.canCheckin {
                if let snapshot = try? await l09GovernanceRead(.roster, scope: eventScope) {
                    roster = Self.l09Roster(snapshot.value)
                    rosterFailed = roster == nil
                } else {
                    rosterFailed = true
                }
            }
        }
        let writes: L09EventOpsWrites = l09EventWrites(clubID: clubID, activityID: activity, model: model,
                                                       topicID: topics?.first?.id, series: series?.first)
        let zoneSwitch: Bool = await eventOpsFlags?.isOn(.clubEventTimezone) ?? false
        guard !Task.isCancelled else { return .loading }
        return .loaded(L09EventOpsHub(canManage: model.canManage, canCheckin: model.canCheckin, topics: topics, series: series,
                                      roster: roster, rosterFailed: rosterFailed, cancelled: cancelled, cancelReason: cancelReason,
                                      leads: leads, writes: writes, zoneSwitch: zoneSwitch))
    }

    // MARK: writes

    func l09EventOpsSend(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsWriteResult {
        guard let session else { return .signedOut }
        let access: ClubGovernanceSessionAccess = session.clubGovernanceAccess
        guard let identity = access.identity, identity.isSignedIn else { return .signedOut }
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        let command: ClubGovernanceCommand
        do {
            command = try Self.l09EventCommand(write, clubID: clubID, requestID: requestID)
        } catch {
            return .refused(message: "")
        }
        guard coordinator.canDispatch(command) else { return .unavailable }
        // An earlier send of this write has no answer yet: nothing leaves again.
        if coordinator.isLocked(command, identity: identity) { return .notConfirmed }
        var confirming: Bool = false
        do {
            let review: ClubGovernanceReview = try await coordinator.prepare(command)
            confirming = true
            let value: ClubGovernanceValue = try await coordinator.confirm(review)
            return .done(id: Self.l09CreatedID(value, operation: command.operation))
        } catch {
            // A cancel: the lock tells whether it left. Held → sent, 结果待确认 with the server's text if it refused;
            // not held → nothing was sent, the page keeps 取消本场.
            if command.operation == .cancelOccurrence {
                if coordinator.isLocked(command, identity: identity) {
                    return .pending(message: (error as? ClubGovernanceFailure)?.message ?? "")
                }
                return Self.l09NotSent(error)
            }
            return Self.l09EventFailure(error, operation: command.operation, state: coordinator.state, confirming: confirming)
        }
    }

    /// A write that never left (no lock held): its error as a plain result.
    static func l09NotSent(_ error: Error) -> L09EventOpsWriteResult {
        if error is URLError { return .network }
        guard let failure = error as? ClubGovernanceFailure else { return .network }
        switch failure {
        case .signedOut: return .signedOut
        case .notConfigured: return .unavailable
        case .rejected(_, let message), .conflict(let message), .unknown(let message): return .refused(message: message ?? "")
        default: return .refused(message: "")
        }
    }

    func l09EventOpsCheck(_ write: L09EventOpsWrite, clubID: Int, requestID: String) async -> L09EventOpsCheck {
        guard let session else { return .unknown }
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        guard let command = try? Self.l09EventCommand(write, clubID: clubID, requestID: requestID) else { return .unknown }
        switch await coordinator.settleUnconfirmed(command) {
        case .applied(let own):
            return own ? .created(id: nil) : .earlierCreated
        case .arrivedElsewhere(let own):
            return own ? .exists : .earlierCreated
        case .refusedLongAfter:
            return .listOnly
        case .absent:
            return .absent
        case .current(let changed):
            return .current(changed: changed)
        case .unknown:
            return .unknown
        }
    }

    func l09EventOpsOccurrences(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<[L09EventOccurrence]> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID, seriesID: seriesID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.occurrences, scope: scope)
            guard let rows = snapshot.value.array else { return .failed(message: "") }
            var out: [L09EventOccurrence] = []
            for (index, row) in rows.enumerated() {
                let moment: ClubGovernanceValue = row["occurrenceAt"]
                out.append(L09EventOccurrence(
                    id: index,
                    activityID: row["activityId"].int,
                    at: ClubOccurrenceClock.instant(moment),
                    rawText: Self.l09Nonempty(.string(moment.text ?? "")),
                    timeZoneID: Self.l09Nonempty(row["timezone"]),
                    cancelled: row["status"] == .string("CANCELLED"),
                    editable: row["editable"].bool,
                    signupCount: row["signupCount"].int,
                    refundedCount: row["refundedCount"].int
                ))
            }
            return out.isEmpty ? .empty : .loaded(out)
        } catch {
            return Self.l09GovernanceFailure(error)
        }
    }

    func l09EventOpsSeriesZone(clubID: Int, topicID: Int, seriesID: Int) async -> CheinLoad<String> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, topicID: topicID, seriesID: seriesID)
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.seriesDetail, scope: scope)
            guard let zone = Self.l09Nonempty(snapshot.value["timezone"]) else { return .empty }
            return .loaded(zone)
        } catch {
            return Self.l09GovernanceFailure(error)
        }
    }

    /// Which writes this build may send here, asked of the coordinator with the command each would send.
    private func l09EventWrites(clubID: Int, activityID: Int?, model: ClubOpsEventAccess, topicID: Int?,
                                series: L09EventSeries?) -> L09EventOpsWrites {
        guard let session else { return .closed }
        let coordinator: ClubGovernanceCoordinator = session.clubGovernanceCoordinator
        func canSend(_ write: L09EventOpsWrite) -> Bool {
            guard let command = try? Self.l09EventCommand(write, clubID: clubID, requestID: UUID().uuidString) else { return false }
            return coordinator.canDispatch(command)
        }
        let today: String = L09EventOpsZone.today(in: L09EventOpsZone.china, now: Date())
        func body(_ topic: Int, lead: Int?) -> L09EventSeriesBody {
            L09EventSeriesBody(topicID: topic, recurrence: "ONCE", startDate: today, startTime: "19:30", occurrenceCount: 1,
                               customDates: nil, capacity: nil, leadMemberID: lead, waitlistEnabled: true, offerMinutes: 30,
                               timeZoneID: nil)
        }
        var create: Bool = false
        var update: Bool = false
        var canCancel: Bool = false
        var cancelPending: Bool = false
        var mark: Bool = false
        if model.canManage, let topicID {
            create = canSend(.create(body(topicID, lead: nil)))
        }
        if model.canManage, let series {
            update = canSend(.update(seriesID: series.id, expectedVersion: series.version ?? 0,
                                  body: body(series.topicID, lead: series.leadMemberID ?? 1)))
        }
        if let activityID {
            // Only a China-market user gets 取消本场: refunds outside China aren't decided. The Core gate can't see
            // this (one build serves both markets and its deployment is always China), so the user's own market decides;
            // an unknown market stays closed.
            if model.canManage, RegionalLaunchConfiguration.storefrontMarket == .china {
                canCancel = canSend(.cancel(activityID: activityID, reason: Self.l09ProbeReason))
            }
            // A cancel sent before (this page, an earlier visit, before a restart) holds its lock until it is seen done.
            if model.canManage, let identity = session.clubGovernanceAccess.identity,
               let probe = try? Self.l09EventCommand(.cancel(activityID: activityID, reason: Self.l09ProbeReason), clubID: clubID,
                                                     requestID: UUID().uuidString) {
                cancelPending = coordinator.isLocked(probe, identity: identity)
            }
            if model.canCheckin { mark = canSend(.mark(activityID: activityID, memberID: 1, arrived: true, expectedVersion: 0)) }
        }
        return L09EventOpsWrites(create: create, update: update, canCancel: canCancel, mark: mark, cancelPending: cancelPending)
    }

    /// Only for asking whether a cancel may be sent; never sent.
    private static let l09ProbeReason: String = "取消本场"

    /// The reason `attendance/correct` carries for 到场 / 未到场 (the page has no reason field for a mark).
    static func l09MarkReason(arrived: Bool) -> String {
        arrived ? "现场标记到场" : "更正为未到场"
    }

    static func l09EventCommand(_ write: L09EventOpsWrite, clubID: Int, requestID: String) throws -> ClubGovernanceCommand {
        switch write {
        case .create(let body):
            var values: [String: ClubGovernanceValue] = l09SeriesValues(body)
            values["defaultLeadMemberId"] = body.leadMemberID.map(ClubGovernanceValue.integer) ?? .null
            values["requestId"] = .string(requestID)
            return try ClubGovernanceCommand(operation: .createSeries,
                                             scope: ClubGovernanceScope(clubID: clubID, topicID: body.topicID), values: values)
        case .update(let seriesID, let expectedVersion, let body):
            var values: [String: ClubGovernanceValue] = l09SeriesValues(body)
            // update-future never moves the leader: the series' own lead is sent back unchanged.
            guard let lead = body.leadMemberID else { throw ClubGovernanceFailure.invalidRequest }
            values["defaultLeadMemberId"] = .integer(lead)
            values["expectedVersion"] = .integer(expectedVersion)
            return try ClubGovernanceCommand(operation: .updateSeries,
                                             scope: ClubGovernanceScope(clubID: clubID, topicID: body.topicID, seriesID: seriesID),
                                             values: values)
        case .cancel(let activityID, let reason):
            return try ClubGovernanceCommand(operation: .cancelOccurrence,
                                             scope: ClubGovernanceScope(clubID: clubID, activityID: activityID),
                                             values: ["reason": .string(reason), "requestId": .string(requestID)])
        case .mark(let activityID, let memberID, let arrived, let expectedVersion):
            return try ClubGovernanceCommand(operation: .correctAttendance,
                                             scope: ClubGovernanceScope(clubID: clubID, activityID: activityID, memberID: memberID),
                                             values: ["arrived": .bool(arrived), "expectedVersion": .integer(expectedVersion),
                                                      "reason": .string(l09MarkReason(arrived: arrived)), "requestId": .string(requestID)])
        }
    }

    /// The series fields both series writes carry. `timezone` only when the body names one (server switch on).
    static func l09SeriesValues(_ body: L09EventSeriesBody) -> [String: ClubGovernanceValue] {
        var values: [String: ClubGovernanceValue] = [
            "recurrenceType": .string(body.recurrence),
            "startDate": .string(body.startDate),
            "startTime": .string(body.startTime),
            "occurrenceCount": .integer(body.occurrenceCount),
            "customDates": body.customDates.map { (dates: [String]) -> ClubGovernanceValue in
                .array(dates.map { (day: String) -> ClubGovernanceValue in .string(day) })
            } ?? .null,
            "capacity": body.capacity.map(ClubGovernanceValue.integer) ?? .null,
            "waitlistEnabled": .bool(body.waitlistEnabled),
            "offerMinutes": .integer(body.offerMinutes)
        ]
        if let zone = body.timeZoneID { values["timezone"] = .string(zone) }
        return values
    }

    /// The new series' id when the create answer names it.
    static func l09CreatedID(_ value: ClubGovernanceValue, operation: ClubGovernanceMutation) -> Int? {
        guard operation == .createSeries else { return nil }
        return value["series"]["id"].int ?? value["seriesId"].int ?? value["id"].int
    }

    /// A failed write as the page's result. An outcome nobody knows is 未确认 (the request stays); a definite answer
    /// before or from the server is a refusal with its text.
    static func l09EventFailure(_ error: Error, operation: ClubGovernanceMutation, state: ClubGovernanceWriteState,
                                confirming: Bool) -> L09EventOpsWriteResult {
        let unknown: Bool = confirming && state == .unknown
        if error is URLError { return unknown ? .notConfirmed : .network }
        guard let failure = error as? ClubGovernanceFailure else { return unknown ? .notConfirmed : .network }
        if failure == .signedOut { return .signedOut }
        // The coordinator kept the lock (no answer, or a refused resend that can't prove the first never arrived):
        // 查看结果, never a refusal that would let the form start over.
        if unknown { return .notConfirmed }
        switch failure {
        case .signedOut:
            return .signedOut
        case .notConfigured:
            return unknown ? .notConfirmed : .unavailable
        case .outcomeLocked, .unknown:
            return .notConfirmed
        case .conflict(let message):
            return operation == .updateSeries ? .conflict : .refused(message: message ?? "")
        case .rejected(let code, let message):
            if code == 409 && operation == .updateSeries { return .conflict }
            return .refused(message: message ?? "")
        case .staleReview, .targetChanged:
            if unknown { return .notConfirmed }
            return operation == .updateSeries ? .conflict : .refused(message: "")
        case .malformed:
            return unknown ? .notConfirmed : .refused(message: "")
        case .forbidden, .invalidRequest, .busy:
            return .refused(message: "")
        }
    }

    private static func l09Version(_ value: ClubGovernanceValue) -> Int? {
        if case .integer(let number) = value, number >= 0 { return number }
        return nil
    }

    // MARK: mapping

    private static func l09Topic(_ fact: ClubOpsEventTopicFact) -> L09EventTopic {
        var priceText: String? = nil
        var free: Bool = false
        switch fact.priceFact {
        case .paid(let amount)?: priceText = amount
        case .free?: free = true
        case nil: break
        }
        return L09EventTopic(
            id: fact.id,
            name: fact.name,
            rangeZh: fact.rangeText(locale: Locale(identifier: "zh_CN")),
            rangeEn: fact.rangeText(locale: Locale(identifier: "en_US")),
            ownClub: fact.ownClub,
            priceText: priceText,
            free: free,
            meetingPoint: fact.meetingPoint,
            sessionTicketCount: fact.sessionTicketCount,
            paymentNotice: fact.paymentNotice
        )
    }

    /// The roster buckets as the old `ClubRosterPresentation` read them; nil when a bucket is missing (malformed).
    private static func l09Roster(_ value: ClubGovernanceValue) -> L09EventRoster? {
        let phoneIncluded: Bool = value["phoneIncluded"].bool == true
        var buckets: [String: [L09RosterPerson]] = [:]
        for bucket in ClubRosterBucket.allCases {
            guard let rows = value[bucket.rawValue].array else { return nil }
            var people: [L09RosterPerson] = []
            var seen: Set<Int> = []
            for row in rows {
                guard let id = row["memberId"].int, id > 0, seen.insert(id).inserted else { continue }
                // O8: another player's number is shown masked (proto roster / call sheet 138****5621, 号码已隐藏);
                // the full number never reaches the page (it has no dialer yet, so nothing needs it).
                let phone: String? = phoneIncluded ? ContactPhoneMask.display(l09CallablePhone(row["phone"])) : nil
                people.append(L09RosterPerson(
                    id: id,
                    name: l09Nonempty(row["nickname"]),
                    phone: phone,
                    waitState: bucket == .waitlist ? l09Nonempty(row["state"]) : nil,
                    correctionVersion: l09Version(row["correctionVersion"])
                ))
            }
            buckets[bucket.rawValue] = people
        }
        let window: ClubGovernanceValue = value["correctionWindow"]
        let operable: Bool? = window["operable"].bool
        return L09EventRoster(
            buckets: buckets,
            correctionStart: operable == nil ? nil : l09Nonempty(window["startAt"]),
            correctionEnd: operable == nil ? nil : l09Nonempty(window["endAt"]),
            correctionOpen: operable
        )
    }

    private static func l09Nonempty(_ value: ClubGovernanceValue) -> String? {
        guard let raw = value.string else { return nil }
        let text: String = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    /// `club-phone-call.js callableNumber`: an 11-digit mainland mobile, or nothing.
    private static func l09CallablePhone(_ value: ClubGovernanceValue) -> String? {
        let raw: String = (value.string ?? value.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.count == 11, raw.hasPrefix("1"), raw.allSatisfy({ (c: Character) -> Bool in c.isNumber }) else { return nil }
        return raw
    }
}
