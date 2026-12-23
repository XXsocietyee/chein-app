import Foundation
import Observation

/// QA-412: the photo agreement question's state for one kit page, without any view. Asked only from a tap
/// (提交这张 before the upload, or the submit). The view shows a system alert while `ticket` is set.
///
/// Presentations must not collide: an alert or card that is still closing makes iOS drop the next one. So the next
/// step waits until `presentationGap` has passed since the tap on 单独同意, and the second question after a server
/// refusal waits the same gap (the submit card may still be closing). A tap while a ticket is open means the alert is
/// not on screen: the old ticket is dropped and the question is asked again.
@MainActor @Observable public final class PhotoConsentPrompt {
    public enum Notice: Equatable, Sendable { case declined, changed, notCompleted, signIn }
    /// About the time a system alert or a card needs to finish closing.
    public static let presentationGap: Double = 0.6

    public private(set) var ticket: PhotoModelConsentGate.Ticket?
    public private(set) var notice: Notice?
    /// True from the tap until the question is on screen, and from 单独同意 until the next step: the tapped button is
    /// disabled and the progress row is shown.
    public private(set) var working = false
    public var asking: Bool { ticket != nil }

    @ObservationIgnored private var gate: PhotoModelConsentGate?
    @ObservationIgnored private var proceed: (@MainActor () -> Void)?
    @ObservationIgnored private var onDecline: (@MainActor () -> Void)?
    @ObservationIgnored private var stillCurrent: @MainActor () -> Bool = { false }
    @ObservationIgnored private let now: @MainActor () -> Double
    @ObservationIgnored private let sleep: @MainActor (Double) async -> Void
    /// Bumped by `reset` (page left or stop changed): a step still waiting from before opens nothing.
    @ObservationIgnored private var lifetime: UInt64 = 0

    public init(now: @escaping @MainActor () -> Double = { ProcessInfo.processInfo.systemUptime },
                sleep: @escaping @MainActor (Double) async -> Void = { seconds in
                    try? await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
                }) {
        self.now = now; self.sleep = sleep
    }

    /// Proceeds at once when the agreement is known (or not needed); otherwise opens the question. Never proceeds
    /// without a gate. `askAgain`: the question after the server's PHOTO_MODEL_CONSENT_REQUIRED.
    @discardableResult
    public func request(gate: PhotoModelConsentGate?, agreementRequired: Bool? = nil, askAgain: Bool = false,
                        stillCurrent: @escaping @MainActor () -> Bool, proceed: @escaping @MainActor () -> Void,
                        declined: (@MainActor () -> Void)? = nil) -> Task<Void, Never>? {
        guard !working, let gate else { return nil }
        if let open = ticket {
            // A tap while a ticket is open: that alert is not on screen. Drop it (records nothing) and ask again.
            self.gate?.abandon(open); gate.abandon(open)
            ticket = nil; self.proceed = nil; onDecline = nil
        }
        working = true; notice = nil
        let started = lifetime
        return Task { [weak self] in
            let start = await gate.begin(agreementRequired: agreementRequired, askAgain: askAgain)
            guard let self else { if case .ask(let open) = start { gate.abandon(open) }; return }
            guard self.lifetime == started else { if case .ask(let open) = start { gate.abandon(open) }; return }
            guard stillCurrent() else {
                if case .ask(let open) = start { gate.abandon(open) }
                self.working = false; return
            }
            switch start {
            case .proceed: self.working = false; proceed()
            case .ask(let open):
                if askAgain {
                    // The submit card may still be closing when the refusal arrives.
                    await self.sleep(Self.presentationGap)
                    guard self.lifetime == started else { gate.abandon(open); return }
                    guard stillCurrent() else { gate.abandon(open); self.working = false; return }
                }
                self.gate = gate; self.stillCurrent = stillCurrent; self.proceed = proceed; self.onDecline = declined
                self.working = false; self.ticket = open
            case .signedOut: self.working = false; self.notice = .signIn
            case .noModelCheck: self.working = false
            }
        }
    }

    /// 单独同意 saves AGREE first; the photo goes on only after the server confirmed it, and not before the alert
    /// has had `presentationGap` to close. 拒绝 sends nothing.
    @discardableResult
    public func answer(_ answer: SeparateConsentFeature.Answer) -> Task<Void, Never>? {
        guard let open = ticket, let gate else { return nil }
        let tappedAt = now()
        let proceed = self.proceed, stillCurrent = self.stillCurrent, onDecline = self.onDecline
        ticket = nil; self.proceed = nil; self.onDecline = nil; working = true
        let started = lifetime
        return Task { [weak self] in
            let result = await gate.finish(open, answer: answer, pageStillCurrent: stillCurrent)
            guard let self, self.lifetime == started else { return }
            switch result {
            case .proceed:
                let left = Self.presentationGap - (self.now() - tappedAt)
                if left > 0 { await self.sleep(left) }
                guard self.lifetime == started else { return }
                self.working = false
                guard stillCurrent() else { self.notice = .changed; return }
                proceed?()
            case .declined: self.working = false; self.notice = .declined; onDecline?()
            case .reconfirm: self.working = false; self.notice = .changed
            case .failed: self.working = false; self.notice = .notCompleted
            }
        }
    }

    /// Page left or stop state changed: an open question is dropped and records nothing, and a step still waiting
    /// (the read, the save or the gap) opens no question, no card and no upload. An agreement the server already
    /// saved stays saved.
    public func reset() {
        if let open = ticket { gate?.abandon(open) }
        lifetime &+= 1
        ticket = nil; proceed = nil; onDecline = nil; notice = nil; working = false
    }
}
