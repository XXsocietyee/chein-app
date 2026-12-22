import CheinRoute
import Combine
import Foundation

/// studio2-public: reads the three steps, sends one write at a time and reads again after it.
///
/// - Success is shown only when the read after a write proves it (`Studio2PublicLogic.proves`).
/// - While an answer is unknown nothing new can be sent; 再查一次 reads again.
/// - A write that did not land keeps its request id: sending the same thing again reuses it.
/// - An answer older than the last change is dropped.
/// - Nothing is stored on the device and nothing is logged.
@MainActor
final class Studio2PublicStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case signedOut
        /// The server part is not open yet: one honest state with a way back.
        case closed
        /// The read failed; 重试.
        case error
    }

    /// The one line above the content after a write.
    enum Note: Equatable {
        /// No answer yet: nothing new can be sent. Action: 再查一次.
        case unknown
        /// Somebody changed it elsewhere; the page shows the new state. Action: 好.
        case changed
        /// The server answered and did not do it.
        case refused
        /// The read shows the write did not land. Sending the same thing again reuses its request id.
        case notApplied
    }

    /// What the read after a write proved.
    enum Success: Equatable {
        case asked, askWithdrawn, passGivenBack, sent, appealSent, sendWithdrawn, released(Int), changed, stopped
    }

    let work: String
    let version: Int
    let source: Studio2PublicSource?
    private let now: () -> Date
    /// The signed-in account (nil = signed out). Only compared, never stored outside memory or logged.
    private let accountID: @MainActor () -> String?
    /// The account the page's state belongs to.
    private var shownAccount: String?

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var snapshot: Studio2PublicSnapshot?
    @Published private(set) var note: Note?
    @Published private(set) var success: Success?
    /// A write is on its way.
    @Published private(set) var busy = false
    /// 再查一次 is reading.
    @Published private(set) var checking = false

    // The author's choices on this page (not stored anywhere).
    @Published var materials = false
    @Published var privacy = false
    @Published var share = 10
    @Published var region = "CN"

    /// The write whose answer is unknown, and the state it was made on.
    private(set) var pending: (write: Studio2PublicWrite, base: Studio2PublicSnapshot)?
    /// The last write that did not land; a write with the same content reuses its request id.
    private(set) var retry: Studio2PublicWrite?
    /// Every read and write takes a new number; an answer for an older number is dropped.
    private var generation = 0
    /// The write and the 再查一次 now running; an account change clears them, so an old one never touches the page.
    private var writeToken: UUID?
    private var checkToken: UUID?
    /// Reads running now (an old write only asks for a read when none is).
    private var loads = 0
    private var choicesFromRelease = -1

    init(work: String, version: Int, source: Studio2PublicSource?, now: @escaping () -> Date = Date.init,
         account: (@MainActor () -> String?)? = nil) {
        self.work = work
        self.version = version
        self.source = source
        self.now = now
        self.accountID = account ?? { Studio2PublicStore.currentAccount }
    }

    var date: Date { now() }

    /// Nothing can be sent: a write is on its way or its answer is unknown.
    var locked: Bool { busy || pending != nil }

    // MARK: read

    func load() async {
        guard let source else { phase = .closed; return }
        guard syncAccount() else { phase = .signedOut; return }
        generation += 1
        let mine = generation
        loads += 1
        defer { loads -= 1 }
        if snapshot == nil { phase = .loading }
        do {
            let read = try await source.read(work: work, version: version)
            guard mine == generation, !Studio2PublicLogic.isOlder(read, than: snapshot) else { return }
            apply(read)
            phase = .ready
        } catch {
            guard mine == generation else { return }
            fail(error, reading: true)
        }
    }

    /// 再查一次: reads again; the unknown write is proven, shown as changed elsewhere, or kept for a retry.
    func recheck() async {
        guard let source else { return }
        guard syncAccount(), snapshot != nil else { await load(); return }
        guard let held = pending, !checking else { return }
        let (write, base) = (held.write, held.base)
        let account = shownAccount
        let token = UUID()
        checkToken = token
        checking = true
        defer { if checkToken == token { checkToken = nil; checking = false } }
        generation += 1
        let mine = generation
        do {
            let read = try await source.read(work: work, version: version)
            guard stillOwned(account, check: token) else { await reloadIfIdle(); return }
            guard mine == generation, !Studio2PublicLogic.isOlder(read, than: snapshot) else { return }
            settle(write, base: base, read: read, answered: false)
        } catch {
            guard stillOwned(account, check: token) else { await reloadIfIdle(); return }
            guard mine == generation else { return }
            if error as? Studio2PublicFailure == .notOpen { phase = .closed }
            // Still unknown: keep the note and the pending write.
        }
    }

    func dismissNote() {
        if note == .unknown { return }
        note = nil
    }

    func clearSuccess() { success = nil }

    /// A write the page could not build from what it has (e.g. a stop with no review id): it did not go through.
    func refuse() {
        guard !locked else { return }
        success = nil
        note = .refused
    }

    private func apply(_ read: Studio2PublicSnapshot) {
        snapshot = read
        // The share and region start from the release once per revision; the author's edits stay until then.
        if read.release.revision != choicesFromRelease {
            choicesFromRelease = read.release.revision
            if read.release.revision > 0, Studio2PublicLogic.validShare(read.release.rollout) {
                share = read.release.rollout
            }
            if read.release.revision > 0, Studio2PublicLogic.validRegion(read.release.region) {
                // An old `…0000` municipality code becomes its city code: the next change sends that.
                region = Studio2PublicRegions.current(read.release.region)
            }
        }
    }

    private func fail(_ error: Error, reading: Bool) {
        switch error as? Studio2PublicFailure {
        case .notOpen: phase = .closed
        case .signedOut: phase = .signedOut
        default: if reading && snapshot == nil { phase = .error }
        }
    }

    static var currentAccount: String? {
        guard let account = CheinData.resolve(Studio2Account.self) else {
            #if DEBUG
            return CheinData.samplesAllowed ? "sample" : nil
            #else
            return nil
            #endif
        }
        return account.id()
    }

    /// When the account changed (or signed out), start again from nothing: no snapshot, pending write, retry, note
    /// or choices of the previous account, and every answer still on its way for it is dropped.
    /// Returns whether someone is signed in.
    private func syncAccount() -> Bool {
        let id = accountID()
        if id != shownAccount {
            shownAccount = id
            generation += 1
            snapshot = nil
            pending = nil
            retry = nil
            note = nil
            success = nil
            materials = false
            privacy = false
            share = 10
            region = "CN"
            choicesFromRelease = -1
            // A write or check still on its way belongs to the old account: it no longer locks the page.
            writeToken = nil
            checkToken = nil
            busy = false
            checking = false
        }
        return id != nil
    }

    // MARK: writes (each one built only when the rules allow it)

    func makeAsk(consent: Bool) -> Studio2PublicWrite? {
        guard let s = snapshot, consent, Studio2PublicLogic.canAsk(s.grant, now: date) else { return nil }
        return reuse(.ask(Studio2PublicAsk(requestId: UUID(), accepted: true, expectedGrantId: s.grant.grantId)))
    }

    /// 撤回申请 (pending) or 放弃资格 (active).
    func makeGiveBack() -> Studio2PublicWrite? {
        guard let s = snapshot, s.grant.grantId > 0, [.pending, .active].contains(s.grant.status) else { return nil }
        return reuse(.giveBack(Studio2PublicGiveBack(requestId: UUID(), grantId: s.grant.grantId, expectedStatus: s.grant.status)))
    }

    func makeSend() -> Studio2PublicWrite? {
        guard let s = snapshot, Studio2PublicLogic.canSend(s, now: date, materials: materials, privacy: privacy) else { return nil }
        return reuse(.send(Studio2PublicSend(requestId: UUID(), work: work, version: version, grantId: s.grant.grantId,
                                             expectedReviewId: s.review.reviewId, materialsAuthorized: true, privacyAuthorized: true)))
    }

    func makeTakeBack() -> Studio2PublicWrite? {
        guard let s = snapshot, Studio2PublicLogic.checkStatus(s) == .pending else { return nil }
        return reuse(.takeBack(Studio2PublicTakeBack(requestId: UUID(), work: work, version: version,
                                                     reviewId: s.review.reviewId, expectedStatus: .pending)))
    }

    func makeRelease(reason: String) -> Studio2PublicWrite? {
        guard let s = snapshot, Studio2PublicLogic.canRelease(s, now: date),
              Studio2PublicLogic.validShare(share), Studio2PublicLogic.validRegion(region),
              Studio2PublicLogic.change(s, version: version, share: share, region: region) != .same,
              let clean = Studio2PublicLogic.cleanReason(reason) else { return nil }
        return reuse(.change(Studio2PublicChange(requestId: UUID(), work: work, version: version,
                                                 expectedRevision: s.release.revision, reviewId: s.review.reviewId,
                                                 rollout: share, region: region, reason: clean)))
    }

    /// 停止公开: share 0, same version, in any step, also after the permission or the review has ended. It never
    /// depends on this version's review: it carries the release's own review id from the status answer, and when
    /// that is missing it leaves the id out rather than inventing one (optional on the server: chengyin#478).
    func makeStop(reason: String) -> Studio2PublicWrite? {
        guard let s = snapshot, Studio2PublicLogic.isOut(s), let clean = Studio2PublicLogic.cleanReason(reason) else { return nil }
        let reviewId = s.release.reviewId.flatMap { $0 > 0 ? $0 : nil }
        return reuse(.change(Studio2PublicChange(requestId: UUID(), work: work, version: s.release.version,
                                                 expectedRevision: s.release.revision, reviewId: reviewId, rollout: 0,
                                                 region: Studio2PublicRegions.current(s.release.region), reason: clean)))
    }

    /// A retry of a write that did not land carries the same request id.
    private func reuse(_ write: Studio2PublicWrite) -> Studio2PublicWrite {
        if let retry, write.sameContent(as: retry) { return retry }
        return write
    }

    /// Sends one write, then reads again. Returns true only when the read proves it.
    @discardableResult
    func perform(_ write: Studio2PublicWrite) async -> Bool {
        guard let source else { return false }
        // Another account (or signed out) since the page read: nothing of the old one is sent; read again.
        guard syncAccount(), let base = snapshot else { await load(); return false }
        guard !locked else { return false }
        // The account and the write this answer belongs to. After every wait, a different account (or a reset)
        // means the answer is dropped: no pending, no note, no generation bump; only a read if none is running.
        let account = shownAccount
        let token = UUID()
        writeToken = token
        busy = true
        note = nil
        success = nil
        generation += 1
        defer { if writeToken == token { writeToken = nil; busy = false } }
        var failure: Error?
        do {
            switch write {
            case .ask(let w): try await source.ask(w)
            case .giveBack(let w): try await source.giveBack(w)
            case .send(let w): try await source.send(w)
            case .takeBack(let w): try await source.takeBack(w)
            case .change(let w): try await source.change(w)
            }
        } catch {
            failure = error
        }
        guard stillOwned(account, write: token) else { await reloadIfIdle(); return false }
        switch failure as? Studio2PublicFailure {
        case nil where failure == nil:
            await readAfter(write, base: base, refused: false, account: account, token: token)
            return success != nil
        case .notOpen?:
            phase = .closed
            return false
        case .signedOut?:
            phase = .signedOut
            return false
        case .refused?:
            retry = nil
            await readAfter(write, base: base, refused: true, account: account, token: token)
            return false
        default:
            // Timeout, 5xx, lost connection: the write may have landed. Keep it until a read says.
            pending = (write, base)
            note = .unknown
            await readAfter(write, base: base, refused: false, answered: false, account: account, token: token)
            return success != nil
        }
    }

    /// The page still belongs to `account`, and the write or check `token` was not cleared by an account change.
    private func stillOwned(_ account: String?, write: UUID? = nil, check: UUID? = nil) -> Bool {
        guard accountID() == account, shownAccount == account else { return false }
        if let write, writeToken != write { return false }
        if let check, checkToken != check { return false }
        return true
    }

    /// After an old write's answer is dropped: read the new account's page unless a read is already running.
    private func reloadIfIdle() async {
        if loads == 0 { await load() }
    }

    private func readAfter(_ write: Studio2PublicWrite, base: Studio2PublicSnapshot, refused: Bool, answered: Bool = true,
                           account: String?, token: UUID) async {
        guard let source else { return }
        generation += 1
        let mine = generation
        do {
            let read = try await source.read(work: work, version: version)
            guard stillOwned(account, write: token) else { await reloadIfIdle(); return }
            guard mine == generation, !Studio2PublicLogic.isOlder(read, than: snapshot) else {
                // An older or superseded answer says nothing about this write: same as a failed read.
                if refused { note = .refused; return }
                pending = (write, base)
                note = .unknown
                return
            }
            if refused {
                apply(read)
                note = Studio2PublicLogic.changedElsewhere(base: base, read: read) ? .changed : .refused
            } else {
                settle(write, base: base, read: read, answered: answered)
            }
        } catch {
            guard stillOwned(account, write: token) else { await reloadIfIdle(); return }
            guard mine == generation else { return }
            if refused { note = .refused; return }
            // The write was sent but the read failed: the answer is unknown.
            pending = (write, base)
            note = .unknown
        }
    }

    /// Decides what a read after `write` shows. `answered`: the server said the write went through.
    private func settle(_ write: Studio2PublicWrite, base: Studio2PublicSnapshot, read: Studio2PublicSnapshot, answered: Bool) {
        if Studio2PublicLogic.proves(write, base: base, read: read) {
            apply(read)
            pending = nil
            retry = nil
            note = nil
            success = Self.success(write, base: base, read: read)
            materials = false
            privacy = false
            return
        }
        if Studio2PublicLogic.changedElsewhere(base: base, read: read) {
            // Something else happened: say so once and show it. The write is not attributed.
            apply(read)
            pending = nil
            retry = nil
            note = .changed
            return
        }
        apply(read)
        if answered {
            // The server said yes but the read does not show it yet: unknown, not success.
            pending = (write, base)
            note = .unknown
        } else {
            // Nothing changed: it did not land (yet). A retry of the same thing reuses the request id.
            pending = nil
            retry = write
            note = .notApplied
        }
    }

    static func success(_ write: Studio2PublicWrite, base: Studio2PublicSnapshot, read: Studio2PublicSnapshot) -> Success {
        switch write {
        case .ask: return .asked
        case .giveBack(let w): return w.expectedStatus == .pending ? .askWithdrawn : .passGivenBack
        case .send: return read.review.appealOf != nil ? .appealSent : .sent
        case .takeBack: return .sendWithdrawn
        case .change(let w):
            if w.rollout == 0 { return .stopped }
            // Out before: 改好了. Not out before (first time, or after a stop): N% 的队长看得到了.
            return Studio2PublicLogic.isOut(base) ? .changed : .released(w.rollout)
        }
    }

    #if DEBUG
    /// CheinHost / previews: open a state from the catalogue on the sample source.
    func debugForce(_ state: String) {
        guard let s = snapshot else { return }
        switch state {
        case "unknown":
            share = 50
            if let w = makeRelease(reason: "反馈不错，多放一些") {
                pending = (w, s)
                note = .unknown
            }
        case "changed":
            note = .changed
        case "signed-out": phase = .signedOut
        case "closed": phase = .closed
        case "error": phase = .error
        case "loading": phase = .loading
        case "more":
            share = 50
        case "swap", "stopped", "appeal-won":
            share = 10
        default: break
        }
    }
    #endif
}
