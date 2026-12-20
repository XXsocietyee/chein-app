import CheinRoute
import Foundation
import L09ClubOffice

/// Live data for the native `club-checkin` page (lane L09ClubOffice, wave 2).
///
/// Old path: L08 `club-checkin` → `CheinSessionPage` bridge → `pages/club/workbench/index` → the 管理 tab's
/// `ClubGovernanceReadView(operation: .checkin, scope: clubID + registrationID)`, which reads
/// `api/club/crm/checkin/detail` through `session.clubGovernanceAccess` and projects it with
/// `ClubCheckinDetailPage.bind` / `ClubCheckinRail`. Same read, same projection here. Read only: the old screen's
/// refund dispatch stays behind `ClubOwnerRefundPanel`'s TEST-only gate (`refundDispatchEnabled == false`).
extension L09ClubOfficeLive: L09CheckinData {
    func l09Checkin(clubID: Int, registrationID: Int) async -> CheinLoad<L09CheckinRecord> {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, registrationID: registrationID)
        let snapshot: ClubGovernanceSnapshot
        do {
            snapshot = try await l09GovernanceRead(.checkin, scope: scope)
        } catch {
            if let failure = error as? ClubGovernanceFailure,
               ClubCheckinRail.stateKind(for: failure) == .missing {
                return .failed(message: L09CheckinMessage.missing)
            }
            return Self.l09GovernanceFailure(error)
        }
        let value: ClubGovernanceValue = snapshot.value
        let page: ClubCheckinDetailPage = ClubCheckinDetailPage.bind(clientCapabilityPresent: true, value: value)
        switch page.phase {
        case .ready(let facts)?:
            var record = Self.l09CheckinRecord(facts: facts, value: value, registrationID: registrationID)
            if snapshot.permissions?.roleCodes.contains("CLUB_OWNER") != true {
                record = record.hidingPersonalData()
            }
            return .loaded(record)
        case .empty?:
            return .failed(message: L09CheckinMessage.missing)
        case .error(let kind)?:
            switch kind {
            case .missing: return .failed(message: L09CheckinMessage.missing)
            case .denied: return .failed(message: L09LoadMessage.noPermission)
            case .error: return .failed(message: "")
            }
        default:
            return .failed(message: "")
        }
    }

    private static func l09CheckinRecord(facts: ClubCheckinDetailPage.Facts, value: ClubGovernanceValue,
                                         registrationID: Int) -> L09CheckinRecord {
        let step: Int = facts.rail.stops.lastIndex { (stop: ClubCheckinRail.Stop) -> Bool in stop.reached } ?? -1
        let paid: String = facts.paidAmountText == ClubCheckinDetailPage.unknownDisplay
            ? facts.paidAmountText
            : ClubMoneyText.display(facts.paidAmountText)
        let cover: String? = ClubCheckinDetailPage.avatar(value["topicCover"])
        let topicID: Int? = value["topicId"].int
        let memberID: Int? = value["memberId"].int
        return L09CheckinRecord(
            registrationID: registrationID,
            displayName: facts.displayName,
            avatarURL: facts.avatar,
            phoneText: facts.phoneText,
            phoneCallable: value["phoneCallable"] == .bool(true),
            statusCode: value["statusCode"].string ?? "",
            statusText: facts.statusText,
            statusTimeText: Self.l09CheckinTime(facts.statusTimeText),
            sessionTimeText: Self.l09CheckinTime(facts.sessionTimeText),
            topicName: facts.topicName,
            topicID: (topicID ?? 0) > 0 ? topicID : nil,
            coverURL: cover,
            orderNo: facts.orderNoText,
            ticketText: facts.ticketText,
            orderTimeText: Self.l09CheckinTime(facts.orderTimeText),
            paidAmountText: paid,
            verifyTimeText: Self.l09CheckinTime(facts.verifyTimeText),
            storeName: facts.storeName,
            operatorName: facts.operatorName,
            railStep: facts.rail.refunded ? -1 : step,
            refunded: facts.rail.refunded,
            memberID: (memberID ?? 0) > 0 ? memberID : nil
        )
    }

    /// The old rows show server times through `LocaleDisplay.civil`; "—" stays "—".
    private static func l09CheckinTime(_ text: String) -> String {
        if text == ClubCheckinDetailPage.unknownDisplay { return text }
        return LocaleDisplay.civil(text, locale: .current)
    }
}
