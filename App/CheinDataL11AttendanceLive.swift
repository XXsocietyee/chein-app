import Foundation
import CheinRoute
import L11Checkout

/// Live 集合与联系 / 到场签到 for the v4 official-detail flow (CheinFeature.v4Review1219).
/// Same service and endpoints as the old attendance screen (`AppSession.popupCloseActions`):
/// - read: `GET /api/official/events/{id}/attendance`, `GET /api/play/contact?activityId=` (MP event-attendance);
/// - writes: only the MP's own SIGNUP commands `attendance-claim` / `attendance-rotate` (`/api/official/signup-command`).
/// The host phone is never put on screen: it only becomes a `tel:` URL after the A alert.
@MainActor
final class L11AttendanceLive: L11AttendanceData {
    private weak var session: AppSession?

    init(session: AppSession) { self.session = session }

    private var service: OfficialAttendanceService? {
        guard let session, session.isSignedIn, let config = session.regionalConfiguration?.apiConfiguration else { return nil }
        return OfficialAttendanceService(configuration: config, transport: session.compositionTransport)
    }

    func attendance(eventID: String) async -> CheinLoad<L11Attendance> {
        guard let id = Int(eventID), id > 0, let service, let session else { return .failed(message: "") }
        do {
            let snapshot = try await service.fetchAttendance(eventID: id, organizer: false, token: session.token)
            let contact = await service.fetchContact(activityID: id, token: session.token)
            return .loaded(Self.map(snapshot, contact: contact))
        } catch {
            return .failed(message: "")
        }
    }

    func claimCode(eventID: String) async -> L11AttendanceWrite {
        await send(eventID, .attendanceClaim)
    }

    func rotateCode(eventID: String) async -> L11AttendanceWrite {
        await send(eventID, .attendanceRotate)
    }

    func dialURL(eventID: String) async -> URL? {
        guard let id = Int(eventID), id > 0, let service, let session,
              let contact = await service.fetchContact(activityID: id, token: session.token) else { return nil }
        let digits = contact.phone.filter { $0.isNumber || $0 == "+" || $0 == "-" }
        guard digits.isEmpty == false else { return nil }
        return URL(string: "tel:\(digits)")
    }

    private func send(_ eventID: String, _ action: OfficialAttendanceAction) async -> L11AttendanceWrite {
        guard let id = Int(eventID), id > 0, let service, let session else { return .unknown }
        do {
            guard let receipt = try await service.sendCommand(eventID: id, action: action, token: session.token) else { return .unknown }
            switch receipt.state {
            case .applied: return .applied
            case .rejected, .cancelled: return .rejected(receipt.message)
            }
        } catch {
            return .unknown
        }
    }

    /// MP `playerView`: meeting line, host row only with a phone, check-in chip from server time.
    static func map(_ snapshot: OfficialAttendanceSnapshot, contact: OfficialPlayContact?) -> L11Attendance {
        let view = OfficialAttendancePlayerView(snapshot: snapshot, contact: contact)
        var meetZh = ""
        var meetEn = ""
        if view.meetName.isEmpty == false {
            if let month = view.meetMonth, let day = view.meetDay {
                meetZh = "\(month)月\(day)日 \(view.meetTime) · \(view.meetName)"
                meetEn = "\(month)/\(day) \(view.meetTime) · \(view.meetName)"
            } else {
                meetZh = view.meetName
                meetEn = view.meetName
            }
        }
        var chip: L11Attendance.Chip?
        if let checkin = view.checkin {
            switch checkin.chip {
            case .done: chip = .done(checkin.doneAt)
            case .closed: chip = .closed
            case .opensAt(let at): chip = .opensAt(at)
            case .open: chip = .open
            }
        }
        var windowZh = ""
        var windowEn = ""
        if let open = snapshot.checkinOpenAtMs, let close = snapshot.checkinCloseAtMs {
            let from = OfficialAttendancePlayerView.beijingStamp(open)
            let to = OfficialAttendancePlayerView.beijingStamp(close)
            windowZh = "\(from.replacingOccurrences(of: "T", with: " ")) 至 \(to.replacingOccurrences(of: "T", with: " "))"
            windowEn = "\(from.replacingOccurrences(of: "T", with: " "))–\(to.replacingOccurrences(of: "T", with: " "))"
        }
        return L11Attendance(
            meetZh: meetZh, meetEn: meetEn,
            mapsURL: view.canNavigate ? OfficialAttendanceDirections.mapsURL(snapshot) : nil,
            hostName: view.hostName, hasPhone: view.phone.isEmpty == false, chip: chip,
            windowZh: windowZh, windowEn: windowEn,
            bib: snapshot.bib, qrImage: snapshot.qrImage, hasCredential: snapshot.credential.isEmpty == false
        )
    }
}

@MainActor
enum L11AttendanceLiveRegistration {
    static func register(_ session: AppSession) {
        guard CheinFeature.v4Review1219 else { return }
        CheinData.register(L11AttendanceData.self, L11AttendanceLive(session: session))
    }
}
