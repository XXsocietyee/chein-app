import CryptoKit
import Foundation

extension AppSession {
    /// Anonymous reader for `subpackageRoam/session?shareToken=`; nil (page shows "unavailable") unless the reviewed deployment approves it.
    func makeRoamShareSnapshotReader() -> (any RoamShareSnapshotReading)? {
        RoamShareSnapshotReaderFactory.make(baseURL: regionalConfiguration?.apiConfiguration?.baseURL, transport: runtimeHTTPTransport,
            approval: composition.isRoamShareSnapshotApproved ? { [weak self] in self?.composition.isRoamShareSnapshotApproved == true } : nil)
    }
    var merchantMarketingCoordinator: MerchantMarketingCoordinator {
        if let retainedMarketing { return retainedMarketing }
        let service = MerchantMarketingService(configuration: regionalConfiguration?.apiConfiguration,
            transport: runtimeHTTPTransport, gates: composition.merchantMarketingGates,
            locks: safetyDirectory("MerchantPredictionLocks").map { MerchantPredictionFileLocks(directory: $0) },
            currentSession: { [weak self] in
                guard let self, let account = self.account, let token = self.token, let service = self.storageScope?.service else { return nil }
                // QA-162: the storage service name (`questify.session.v2.<base64>`) is longer than the 64 bytes a marketing
                // scope (and its prediction-lock directory name) allows, so the scope was always nil and 营销 / 预测 told a
                // signed-in merchant to sign in. A stable digest of it keeps the namespace short and per-deployment.
                return try? MerchantMarketingScope(namespace: Self.merchantMarketingNamespace(service), accountID: account.id,
                                                   epoch: self.gate.currentStamp, token: token)
            }, onUnauthorized: { [weak self] captured in
                guard let self, self.account?.id == captured.accountID, self.token == captured.token else { return }
                self.expireIfMatching(error: APIError.unauthorized, stamp: captured.epoch, credential: captured.token)
            })
        let model = MerchantMarketingCoordinator(service: service); retainedMarketing = model; return model
    }
    /// `mkt.` + the first 32 hex digits of SHA-256(storage service): 36 bytes, the same for a deployment across launches.
    static func merchantMarketingNamespace(_ service: String) -> String {
        "mkt." + SHA256.hash(data: Data(service.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined()
    }
    func prepareDoorRuntime() {
        guard retainedDoorQueue == nil, let configuration = regionalConfiguration?.apiConfiguration, let namespace = storageScope?.service,
              let directory = safetyDirectory("DoorReferralSafety/" + namespace) else { return }
        let service = DoorReferralService(configuration: configuration, transport: runtimeHTTPTransport,
            // P1-15: MP index.js:454 sends /api/user/setInviter. mp-nav r3: MP index.js:379 `consumeDoorScene` sends the venue door code
            // to /api/play/scan-entry (liveInProduction, playPaths lease); off, every door QR landed on 这张码暂时打不开.
            scanEnabled: true, bindingEnabled: true,
            currentSession: { [weak self] in self?.doorReferralSession ?? DoorReferralSession(accountID: nil, epoch: UUID(), token: nil, restored: false) })
        retainedDoorQueue = DoorReferralQueue(store: DoorReferralFileStore(url: directory.appendingPathComponent("referrals-v1.json")), service: service,
            currentSession: { [weak self] in self?.doorReferralSession ?? DoorReferralSession(accountID: nil, epoch: UUID(), token: nil, restored: false) })
        retainedDoorCoordinator = DoorEntryCoordinator(session: doorReferralSession, service: service)
    }
    var doorReferralQueue: DoorReferralQueue? { prepareDoorRuntime(); return retainedDoorQueue }
    /// MP referral.js `capture` plus the home inviter, called first in `receiveNativeURL` (stored before routing drops the query).
    /// A numeric inviter also joins the existing setInviter queue. That bind is not a payout.
    func captureIncomingShare(_ url: URL) {
        let captured = IncomingShareCaptureStore.record(url)
        if let raw = captured.inviterID {
            try? doorReferralQueue?.capture(raw)
        }
    }
    /// mp-nav r3: MP index.js:388 resends scan-entry once after the guest's 登录后继续. Sign-in sets the token before the
    /// account, so the guest's door code waits in `guestDoorResend` until the account arrives (`dismissNativeEntry` clears it).
    func holdGuestDoor(_ door: DoorIntent, oldAccount: Int?) {
        if oldAccount == nil, DoorParsing.scene(door.scene) != nil { guestDoorResend = door }
    }
    func resendGuestDoor(oldAccount: Int?) {
        guard let door = guestDoorResend, oldAccount == nil, account != nil, token != nil else { return }
        guestDoorResend = nil
        receiveNativeIntent(.door(DoorIntent(scene: door.scene, inviter: nil)))
    }
    var doorEntryCoordinator: DoorEntryCoordinator? { prepareDoorRuntime(); return retainedDoorCoordinator }
}
