import CheinDesign
import CheinRoute
import SwiftUI

// MARK: - Live data seam for `club-checkin` (核销详情)
//
// The app registers `L09ClubOfficeLive` as `L09CheckinData` (App/CheinDataL09ClubOfficeCheckinLive.swift). It reads
// `api/club/crm/checkin/detail` through the same `ClubGovernanceAccess` read (`.checkin`, scope clubId +
// registrationId) the old `ClubGovernanceReadView(operation: .checkin)` used, and maps it into `L09CheckinRecord`.
// Read only: 清退并退款 stays off in the live page (Core `ClubCheckinDetailPage.refundDispatchEnabled == false`).

/// One check-in record, every text exactly as the server sent it ("—" for unknown).
public struct L09CheckinRecord: Sendable, Equatable {
    public let registrationID: Int
    public let displayName: String
    /// Remote avatar URL, or nil (the page then shows the initial).
    public let avatarURL: String?
    public let phoneText: String
    public let phoneCallable: Bool
    /// `VERIFIED`, `REFUNDED`, `CANCELLED`, … (drives the status tone).
    public let statusCode: String
    public let statusText: String
    public let statusTimeText: String
    public let sessionTimeText: String
    public let topicName: String
    public let topicID: Int?
    public let coverURL: String?
    public let orderNo: String
    public let ticketText: String
    public let orderTimeText: String
    public let paidAmountText: String
    public let verifyTimeText: String
    public let storeName: String
    public let operatorName: String
    /// 0 已报名 · 1 已接洽 · 2 已核销 · 3 已评价; -1 lights nothing (refunded or unknown).
    public let railStep: Int
    public let refunded: Bool
    /// The customer's member id, when the record carries one (查看客户).
    public let memberID: Int?

    public init(registrationID: Int, displayName: String, avatarURL: String?, phoneText: String, phoneCallable: Bool,
                statusCode: String, statusText: String, statusTimeText: String, sessionTimeText: String, topicName: String,
                topicID: Int?, coverURL: String?, orderNo: String, ticketText: String, orderTimeText: String,
                paidAmountText: String, verifyTimeText: String, storeName: String, operatorName: String, railStep: Int,
                refunded: Bool, memberID: Int?) {
        self.registrationID = registrationID
        self.displayName = displayName
        self.avatarURL = avatarURL
        self.phoneText = phoneText
        self.phoneCallable = phoneCallable
        self.statusCode = statusCode
        self.statusText = statusText
        self.statusTimeText = statusTimeText
        self.sessionTimeText = sessionTimeText
        self.topicName = topicName
        self.topicID = topicID
        self.coverURL = coverURL
        self.orderNo = orderNo
        self.ticketText = ticketText
        self.orderTimeText = orderTimeText
        self.paidAmountText = paidAmountText
        self.verifyTimeText = verifyTimeText
        self.storeName = storeName
        self.operatorName = operatorName
        self.railStep = railStep
        self.refunded = refunded
        self.memberID = memberID
    }

    /// Owner decision #30 / #43: admins may redeem, and the phone stays with the club owner.
    public func hidingPersonalData() -> L09CheckinRecord {
        L09CheckinRecord(registrationID: registrationID, displayName: displayName, avatarURL: avatarURL,
                         phoneText: "", phoneCallable: false, statusCode: statusCode, statusText: statusText,
                         statusTimeText: statusTimeText, sessionTimeText: sessionTimeText, topicName: topicName,
                         topicID: topicID, coverURL: coverURL, orderNo: orderNo, ticketText: ticketText,
                         orderTimeText: orderTimeText, paidAmountText: paidAmountText, verifyTimeText: verifyTimeText,
                         storeName: storeName, operatorName: operatorName, railStep: railStep, refunded: refunded,
                         memberID: memberID)
    }
}

/// Live read for `club-checkin`.
@MainActor public protocol L09CheckinData: AnyObject {
    /// `.checkin` for one registration. A 404 is `L09CheckinMessage.missing` (the page's 链接已失效 state); a refusal is
    /// `L09LoadMessage.noPermission`; a transport failure is `L09LoadMessage.offline`.
    func l09Checkin(clubID: Int, registrationID: Int) async -> CheinLoad<L09CheckinRecord>
}

public enum L09CheckinMessage {
    /// The record does not exist (or the link named none): the page's `expired` state.
    public static let missing = "l09.checkin.missing"
}

enum L09CheckinLiveMap {
    @MainActor static var data: L09CheckinData? { CheinData.resolve(L09CheckinData.self) }

    static func state(for message: String) -> String {
        switch message {
        case L09CheckinMessage.missing, L09LoadMessage.missingParam: return "expired"
        case L09LoadMessage.noPermission: return "no-permission"
        default: return "error"
        }
    }

    static func tone(_ code: String) -> Color {
        switch code {
        case "VERIFIED": return CheinColor.success
        case "REFUNDED", "CANCELLED": return CheinColor.destructive
        default: return CheinColor.warning
        }
    }
}

/// A server picture (avatar / topic cover). A non-http path or a failed load shows `fallback`.
struct L09CheckinRemoteImage<Fallback: View>: View {
    let url: String?
    @ViewBuilder var fallback: () -> Fallback

    var body: some View {
        if let raw = url, raw.hasPrefix("http"), let link = URL(string: raw) {
            AsyncImage(url: link) { (phase: AsyncImagePhase) in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    fallback()
                }
            }
        } else {
            fallback()
        }
    }
}
