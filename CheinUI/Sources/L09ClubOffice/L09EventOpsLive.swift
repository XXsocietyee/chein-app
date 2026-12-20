import CheinRoute
import Foundation
import SwiftUI

// MARK: - Live data seam for `club-event-ops` (活动运营, wave 2)
//
// The app's `L09ClubOfficeLive` conforms in App/CheinDataL09ClubOfficeEventOpsLive.swift, ordering the same governance
// reads the old `ClubOpsEventView` hub made: `access/me` (who may manage / check in), `event-ops/topics`,
// `event-ops/series/list`, and for one session `occurrence/status` and `event-ops/roster`. Reads only: creating or
// editing series, cancelling a session and marking arrivals stay with their review/confirm flows (not wired here).
// When nothing is registered the page keeps the prototype sample data.

/// One topic a session can be opened for (`event-ops/topics`).
public struct L09EventTopic: Sendable, Equatable, Identifiable {
    public let id: Int
    /// nil when the server sent no name (未命名主题).
    public let name: String?
    /// 「M月d日–M月d日」 in Chinese and English; nil for 日期未定.
    public let rangeZh: String?
    public let rangeEn: String?
    /// 自有 (this club's own topic) or 合作.
    public let ownClub: Bool
    /// The checkout price without the currency sign (`128`); nil when the read sent none.
    public let priceText: String?
    /// True for a price at or below zero (免费).
    public let free: Bool
    public let meetingPoint: String?
    public let sessionTicketCount: Int
    /// The no-online-payment warning, empty when payment works.
    public let paymentNotice: String

    public init(id: Int, name: String?, rangeZh: String?, rangeEn: String?, ownClub: Bool, priceText: String?, free: Bool,
                meetingPoint: String?, sessionTicketCount: Int, paymentNotice: String) {
        self.id = id
        self.name = name
        self.rangeZh = rangeZh
        self.rangeEn = rangeEn
        self.ownClub = ownClub
        self.priceText = priceText
        self.free = free
        self.meetingPoint = meetingPoint
        self.sessionTicketCount = sessionTicketCount
        self.paymentNotice = paymentNotice
    }
}

/// One series row (`event-ops/series/list`).
public struct L09EventSeries: Sendable, Equatable, Identifiable {
    public let id: Int
    public let topicID: Int
    public let topicName: String?
    /// `ONCE`, `WEEKLY` or `CUSTOM_DATES`.
    public let recurrence: String
    public let waitlistEnabled: Bool?

    public init(id: Int, topicID: Int, topicName: String?, recurrence: String, waitlistEnabled: Bool?) {
        self.id = id
        self.topicID = topicID
        self.topicName = topicName
        self.recurrence = recurrence
        self.waitlistEnabled = waitlistEnabled
    }
}

/// One roster member (`event-ops/roster`).
public struct L09RosterPerson: Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String?
    /// A callable mainland mobile when the server included phones; nil otherwise.
    public let phone: String?
    /// The waitlist row's server state (waitlist bucket only).
    public let waitState: String?

    public init(id: Int, name: String?, phone: String?, waitState: String?) {
        self.id = id
        self.name = name
        self.phone = phone
        self.waitState = waitState
    }
}

/// The roster buckets `registered`, `waitlist`, `arrived`, `noShow`, and the correction window the server sent.
public struct L09EventRoster: Sendable, Equatable {
    public let buckets: [String: [L09RosterPerson]]
    public let correctionStart: String?
    public let correctionEnd: String?

    public init(buckets: [String: [L09RosterPerson]], correctionStart: String?, correctionEnd: String?) {
        self.buckets = buckets
        self.correctionStart = correctionStart
        self.correctionEnd = correctionEnd
    }
}

/// The hub in one read pass. A nil list is a failed read of that part (the page's inline error); the hub itself
/// fails only when `access/me` fails.
public struct L09EventOpsHub: Sendable, Equatable {
    public let canManage: Bool
    public let canCheckin: Bool
    public let topics: [L09EventTopic]?
    public let series: [L09EventSeries]?
    /// nil when no session is open or the roster read failed (`rosterFailed`).
    public let roster: L09EventRoster?
    public let rosterFailed: Bool
    /// The session's cancellation (`occurrence/status`): nil while active or unknown.
    public let cancelled: Bool
    public let cancelReason: String?

    public init(canManage: Bool, canCheckin: Bool, topics: [L09EventTopic]?, series: [L09EventSeries]?, roster: L09EventRoster?,
                rosterFailed: Bool, cancelled: Bool, cancelReason: String?) {
        self.canManage = canManage
        self.canCheckin = canCheckin
        self.topics = topics
        self.series = series
        self.roster = roster
        self.rosterFailed = rosterFailed
        self.cancelled = cancelled
        self.cancelReason = cancelReason
    }
}

/// A live event-ops write. The app's governance page for it owns the form, the dispatch authorization and the readback.
public enum L09EventOpsWrite: Sendable, Equatable {
    case createSeries
    case editSeries(seriesID: Int, topicID: Int)
    case cancelSession
    case correctArrival
}

@MainActor public protocol L09EventOpsData: AnyObject {
    /// `activityID` is the one session the link names (`activityId`), nil for the club hub.
    func l09EventOpsHub(clubID: Int, activityID: Int?) async -> CheinLoad<L09EventOpsHub>
    /// The app page that performs `write`, or nil when this session cannot (the entry stays hidden).
    func l09EventOpsWritePage(_ write: L09EventOpsWrite, clubID: Int, activityID: Int?) -> AnyView?
}

enum L09EventOpsLive {
    @MainActor static var data: L09EventOpsData? { CheinData.resolve(L09EventOpsData.self) }
}
