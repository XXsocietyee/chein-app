import AVFoundation
import CheinRoute
import Combine
import Foundation
import L09ClubOffice
import SwiftUI
import UIKit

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
            return .loaded(Self.l09CheckinRecord(facts: facts, value: value, registrationID: registrationID))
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
            memberID: (memberID ?? 0) > 0 ? memberID : nil,
            timeZoneID: Self.l09CheckinField(value["timezone"]),
            sessionStartUtc: Self.l09CheckinField(value["startAtUtc"])
        )
    }

    /// The server's own time text (China time); the page writes it in the approved forms and the phone's zone.
    private static func l09CheckinTime(_ text: String) -> String {
        text
    }

    /// An optional text field: nil when absent, blank or not text.
    private static func l09CheckinField(_ value: ClubGovernanceValue) -> String? {
        let text: String = value.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.isEmpty ? nil : text
    }
}

// MARK: - 扫码签到 for theme tickets (CheinUI CheckinScan.swift)
//
// Same write as the club 扫码核销 (`AppSession.clubScanSubmit` → `ClubScanClient`, bodies admitted by
// `MPFirstClubApprovals.acceptsClubScan`), narrowed to theme tickets (`ClubScanRoute` dynamic-ticket / legacy-ticket):
// group codes and coupons are not sent from here. The camera is the `NativeQRScanner` session, as on the place page.
extension L09ClubOfficeLive: L09CheckinScanData {
    private static let l09TicketKinds: Set<String> = ["dynamic-ticket", "legacy-ticket"]

    var l09ScanOpen: Bool {
        guard let session, l09SignedIn, ClubScanWrite.enabled, session.clubScanSubmit != nil,
              let configuration = session.regionalConfiguration else { return false }
        return configuration.showsRoute("/api/registration/scan_dynamic_code")
            && configuration.showsRoute("/api/club/access/me")
    }

    var l09SessionToolsOpen: Bool {
        guard let session, l09SignedIn, let configuration = session.regionalConfiguration,
              configuration.apiConfiguration != nil else { return false }
        return configuration.showsRoute("/api/club/roles/list")
            && configuration.showsRoute("/api/club/roles/assign")
            && configuration.showsRoute("/api/club/event-notification/send")
    }

    var l09ScanAccount: String {
        guard let session else { return "" }
        return String(session.sessionRevision)
    }

    func l09ScanEngine() -> L09ScanEngine {
        L09ScanEngineLive(session: QRScannerSession())
    }

    func l09ScanTicket(_ code: String, clubID: Int, registrationID: Int) async -> L09ScanAnswer {
        guard let session, let submit = session.clubScanSubmit else { return .refused }
        guard case .ready(let matched) = ClubScanRoute.resolve(code), Self.l09TicketKinds.contains(matched.kind) else {
            return .unknownCode
        }
        let stamp: UInt64 = session.sessionRevision
        // The club's own grants, as club detail reads them before its 扫码 (`ClubScanWrite.mayScan`).
        let permissions: ClubGovernancePermissions
        do {
            let snapshot: ClubGovernanceSnapshot = try await l09GovernanceRead(.access, scope: ClubGovernanceScope(clubID: clubID))
            guard let granted = snapshot.permissions else { return .refused }
            permissions = granted
        } catch {
            guard session.sessionRevision == stamp else { return .stale }
            return Self.l09ScanAccessFailure(error)
        }
        guard session.sessionRevision == stamp, !Task.isCancelled else { return .stale }
        let canGovern: Bool = permissions.roleCodes.contains("CLUB_OWNER") || permissions.roleCodes.contains("CLUB_CO_OWNER")
        let canCheckIn: Bool = Self.l09CanCheckIn(permissions)
        guard ClubScanWrite.mayScan(canGovern: canGovern, canManageActivities: canCheckIn) else { return .refused }
        do {
            let sent: Bool = try await submit(code, canGovern, canCheckIn)
            guard session.sessionRevision == stamp else { return .stale }
            return sent ? .checkedIn : .unknownCode
        } catch let refusal as MPGapServerRefusal {
            guard session.sessionRevision == stamp else { return .stale }
            return L09ScanRules.refusal(code: refusal.code, message: refusal.message)
        } catch {
            guard session.sessionRevision == stamp else { return .stale }
            return Self.l09ScanSendFailure(error)
        }
    }

    func l09CheckinSession(clubID: Int, registrationID: Int) async -> L09CheckinSession? {
        let scope: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, registrationID: registrationID)
        guard let snapshot = try? await l09GovernanceRead(.checkin, scope: scope) else { return nil }
        let activityID: Int? = snapshot.value["activityId"].int
        guard let activityID, activityID > 0, let granted = snapshot.permissions else { return nil }
        // The same grants the 角色 and 通知 pages ask for, for this one session.
        let event: ClubGovernanceScope = ClubGovernanceScope(clubID: clubID, activityID: activityID)
        let notify: ClubNotifyCapability = ClubNotifyCapability(permissions: granted, scope: event)
        return L09CheckinSession(activityID: activityID,
                                 managesLeads: granted.allows(ClubGovernanceRead.roles.permission, scope: event),
                                 notifiesMembers: notify.canSendEventAudience)
    }

    /// Owner, co-owner, operator, or a lead / check-in role of one of the club's sessions.
    private static func l09CanCheckIn(_ permissions: ClubGovernancePermissions) -> Bool {
        if permissions.permissions.contains("club:activity:manage") || permissions.permissions.contains("club:event:checkin") {
            return true
        }
        return permissions.eventAccesses.contains { (access: ClubGovernanceValue) -> Bool in
            let roles: [ClubGovernanceValue] = access["roleCodes"].array ?? []
            return roles.contains(.string("EVENT_LEAD")) || roles.contains(.string("EVENT_CHECKIN"))
        }
    }

    /// The grants read failed: nothing was sent.
    private static func l09ScanAccessFailure(_ error: Error) -> L09ScanAnswer {
        if let failure = error as? ClubGovernanceFailure {
            switch failure {
            case .signedOut: return .signedOut
            case .forbidden: return .refused
            default: return .offline
            }
        }
        return .offline
    }

    /// The write failed without a business answer. Only a failure before sending is "not checked in"; any other may
    /// follow a check-in the server made, so it is unconfirmed and the page reads the record again.
    private static func l09ScanSendFailure(_ error: Error) -> L09ScanAnswer {
        if let api = error as? APIError {
            switch api {
            case .unauthorized: return .signedOut
            case .invalidRequest, .notConfigured, .invalidConfiguration: return .unknownCode
            case .httpStatus(let status): return (400..<500).contains(status) ? .refused : .unconfirmed
            default: return .unconfirmed
            }
        }
        if let url = error as? URLError {
            switch url.code {
            case .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed: return .offline
            default: return .unconfirmed
            }
        }
        return .unconfirmed
    }
}

/// The `NativeQRScanner` session behind the 扫码签到 sheet (as `L03ScanEngineLive` on the place page), plus the torch.
@MainActor final class L09ScanEngineLive: L09ScanEngine {
    private let session: QRScannerSession
    private var changes: AnyCancellable?

    init(session: QRScannerSession) {
        self.session = session
        super.init()
        changes = session.objectWillChange.sink { [weak self] _ in
            Task { @MainActor [weak self] in self?.publish() }
        }
        publish()
    }

    private func publish() {
        let next: L09ScanPhase = Self.phase(session.status, active: session.isActive)
        if next != phase {
            phase = next
        } else {
            objectWillChange.send()
        }
    }

    private static func phase(_ status: QRScannerSession.Status, active: Bool) -> L09ScanPhase {
        switch status {
        case .checking: return .checking
        case .permissionRequired: return .askPermission
        case .requestingPermission: return .requesting
        case .denied: return .denied
        case .restricted: return .restricted
        case .unsupported, .misconfigured: return .unsupported
        case .unavailable: return .unavailable
        case .ready: return active ? .ready : .paused
        case .finished: return .finished
        }
    }

    override func begin(active: Bool) { session.begin(isActive: active) }

    override func setActive(_ active: Bool) { session.setActive(active) }

    override func end() {
        _ = setTorch(false)
        session.end()
    }

    override func requestPermission() { session.requestPermission() }

    override func retry() { session.retry() }

    override func resume() { session.resume() }

    override func camera(onCode: @escaping (String) -> Void) -> AnyView? {
        let attempt: UUID = session.attempt
        return AnyView(
            QRScannerCamera(
                onPayload: { [weak self] (payload: String) in
                    guard let self, let accepted = self.session.accept(payload, attempt: attempt) else { return }
                    onCode(accepted)
                },
                onUnavailable: { [weak self] in self?.session.scannerBecameUnavailable(attempt: attempt) }
            )
            .id(attempt)
        )
    }

    override var torchAvailable: Bool { AVCaptureDevice.default(for: .video)?.hasTorch == true }

    override func setTorch(_ on: Bool) -> Bool {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return false }
        if !on, device.torchMode == .off { return true }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            if on {
                guard device.isTorchAvailable else { return false }
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            return true
        } catch {
            return false
        }
    }

    override func openSettings() {
        // This fixed system URL is unrelated to any scanned content.
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}
