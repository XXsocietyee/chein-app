import CheinRoute
import Foundation
import L09ClubOffice
import SwiftUI

/// Live `club-event-ops` (活动运营) for lane L09ClubOffice: the same reads, in the same order, as the old
/// `ClubOpsEventView` hub (`session.clubGovernanceAccess`): `.access` → `ClubOpsEventAccess`, then `.eventTopics`
/// (`ClubOpsEventTopicNames.facts`) and `.series` (`ClubOpsEventSeriesList`) for a manager, and for one session
/// `.occurrenceStatus` (`ClubOpsEventCancellation`) and `.roster` for a check-in role.
extension L09ClubOfficeLive: L09EventOpsData {
    /// The governance page that hosts each write's form, dispatch authorization and readback, as the old hub opened it:
    /// 创建排期 from `.eventTopics`, 编辑未来场次 from `.seriesDetail`, 取消本场 from `.occurrenceStatus`, 更正签到 from `.roster`.
    func l09EventOpsWritePage(_ write: L09EventOpsWrite, clubID: Int, activityID: Int?) -> AnyView? {
        guard clubID > 0, let session, let g = session.clubManagementContext.governance else { return nil }
        let operation: ClubGovernanceRead
        let scope: ClubGovernanceScope
        switch write {
        case .createSeries:
            operation = .eventTopics
            scope = ClubGovernanceScope(clubID: clubID)
        case .editSeries(let seriesID, let topicID):
            guard seriesID > 0, topicID > 0 else { return nil }
            operation = .seriesDetail
            scope = ClubGovernanceScope(clubID: clubID, topicID: topicID, seriesID: seriesID)
        case .cancelSession, .correctArrival:
            guard let activityID, activityID > 0 else { return nil }
            operation = write == .cancelSession ? .occurrenceStatus : .roster
            scope = ClubGovernanceScope(clubID: clubID, activityID: activityID)
        }
        return AnyView(
            NavigationStack {
                ClubGovernanceReadView(operation: operation, scope: scope, identity: session.clubIdentity, access: g.access, coordinator: g.coordinator)
            }
            .environment(\.clubEnrollmentProfile, g.enrollmentProfile)
            .environment(\.clubOwnerRefundCoordinator, g.ownerRefund)
            .environment(\.clubOpsTimeFactory, g.opsTimeFactory)
            .environment(\.clubCustomerTopics, g.customerTopics)
            .environment(\.clubStoryTemplates, g.storyTemplates)
            .environment(\.clubTerminalSessions, g.terminalSessions)
            .environment(\.clubOwnerFunds, g.ownerFunds)
        )
    }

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
                series = rows.map { (row: ClubOpsEventSeriesRow) -> L09EventSeries in
                    L09EventSeries(id: row.id, topicID: row.topicID, topicName: row.topicName,
                                   recurrence: row.recurrence, waitlistEnabled: row.waitlistEnabled)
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
        return .loaded(L09EventOpsHub(canManage: model.canManage, canCheckin: model.canCheckin, topics: topics, series: series,
                                      roster: roster, rosterFailed: rosterFailed, cancelled: cancelled, cancelReason: cancelReason))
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
                let phone: String? = phoneIncluded ? l09CallablePhone(row["phone"]) : nil
                people.append(L09RosterPerson(
                    id: id,
                    name: l09Nonempty(row["nickname"]),
                    phone: phone,
                    waitState: bucket == .waitlist ? l09Nonempty(row["state"]) : nil
                ))
            }
            buckets[bucket.rawValue] = people
        }
        let window: ClubGovernanceValue = value["correctionWindow"]
        let operable: Bool? = window["operable"].bool
        return L09EventRoster(
            buckets: buckets,
            correctionStart: operable == nil ? nil : l09Nonempty(window["startAt"]),
            correctionEnd: operable == nil ? nil : l09Nonempty(window["endAt"])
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
