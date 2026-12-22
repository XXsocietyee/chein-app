import CheinDesign
import Foundation

// sc-find / sc-item — the page's states and rules, without views (so they can be tested).

/// What the page shows. Each case has the route state id the review panel and the HTML prototype use.
enum L21ShopPhase: Equatable, Sendable {
    case loading
    /// Switch off or no live source: one line and a way back.
    case notOpen
    case signedOut
    /// No network: the request did not leave the phone. 重试.
    case offline
    /// The server did not answer, answered with an error, or asked to wait: 没收到回答, 重试.
    case noAnswer
    /// The item does not exist any more, or the page has no item id: 这件东西不在了.
    case gone
    /// The system's plane coaching is up. `lowLight`: tracking says there is too little light.
    case seeking(lowLight: Bool)
    /// No table found in the dark: offer the code.
    case tooDark
    /// The camera was refused: the code and the settings.
    case noCamera
    /// The object stands on the table in the camera.
    case placed
    /// The object on the stand without the camera, before it is taken (`object`; `no-ar` on devices without AR).
    case stand(noAR: Bool)
    /// The six characters, and why they are asked for (the line under the cells).
    case code(L21ShopCodeWhy)
    /// The second form: only from the server's answer (or an item already found).
    case found(L21ShopFound)
    /// Outline, shop, address, 去这家店.
    case notHere
    /// Outline and the hint (the server gives players only the hint, never the hours).
    case notNow
    /// Outline and the end date.
    case ended

    var stateID: String {
        switch self {
        case .loading: "loading"
        case .notOpen: "not-open"
        case .signedOut: "signed-out"
        case .offline: "offline"
        case .noAnswer: "no-answer"
        case .gone: "gone"
        case let .seeking(lowLight): lowLight ? "low-light" : "coaching"
        case .tooDark: "too-dark"
        case .noCamera: "no-camera"
        case .placed: "placed"
        case let .stand(noAR): noAR ? "no-ar" : "object"
        case let .code(why): why.stateID
        case .found: "collected"
        case .notHere: "not-here"
        case .notNow: "hidden"
        case .ended: "ended"
        }
    }

    /// Phases in which the object can be taken.
    var canTake: Bool {
        switch self {
        case .placed, .stand: true
        default: false
        }
    }
}

/// Why the code page is shown.
enum L21ShopCodeWhy: Equatable, Sendable {
    /// From the menu, the camera or the stand: no line.
    case asked
    /// The server said the code is not this shop's.
    case wrong
    /// The position was refused or not good enough: 没看清你的位置，打柜台上的码.
    case noLocation

    var stateID: String {
        switch self {
        case .asked: "code"
        case .wrong: "wrong-code"
        case .noLocation: "no-location"
        }
    }
}

/// One position reading for the presence check.
enum L21ShopFix: Equatable, Sendable {
    case fix(latitude: Double, longitude: Double, accuracy: Double)
    case denied
    case unavailable

    static let maximumAccuracy = 100.0

    /// A proof only when the reading is good enough; otherwise the page offers the code.
    var proof: L21ShopProof? {
        guard case let .fix(latitude, longitude, accuracy) = self, accuracy.isFinite, accuracy >= 0, accuracy <= Self.maximumAccuracy,
              (-90...90).contains(latitude), (-180...180).contains(longitude), !(latitude == 0 && longitude == 0) else { return nil }
        return .position(latitude: latitude, longitude: longitude, accuracy: accuracy)
    }
}

@MainActor
final class L21ShopFlow: ObservableObject {
    @Published private(set) var phase: L21ShopPhase
    @Published private(set) var item: L21ShopItem?
    /// 记下在哪找到的: off at every start, never stored.
    @Published var recordPlace = false
    @Published var code = "" {
        didSet {
            let clean = L21ShopCode.normalize(code)
            if clean != code { code = clean; return }
            if phase == .code(.wrong), clean != wrongCode { phase = .code(codeWhy) }
        }
    }
    /// A request is on its way.
    @Published private(set) var busy = false
    /// 删除找到记录 waits for this confirmation.
    @Published var confirmingDelete = false
    /// A delete did not go through; the view shows a short note once.
    @Published var deleteFailed = false
    /// After a delete: the record is gone.
    @Published private(set) var deleted = false

    let itemID: String
    private let source: any L21ShopSource
    private var attempt = L21ShopAttempt()
    private var wrongCode: String?
    /// Why the code page was opened, restored after a wrong code is changed.
    private var codeWhy: L21ShopCodeWhy = .asked
    /// What 重试 does.
    private var retry: Retry = .load
    private enum Retry {
        case load
        /// After an unknown result only: the same proof and the same request id.
        case resend(L21ShopProof)
        /// After any other failure: a new position (or the typed code again), with a new request id.
        case again(code: String?)
        case delete
    }

    init(itemID: String, source: any L21ShopSource, phase: L21ShopPhase = .loading) {
        self.itemID = itemID
        self.source = source
        self.phase = phase
    }

    // MARK: loading

    /// Reads the item and picks the first phase. `arSupported`: the device can run world tracking.
    func load(arSupported: Bool) async {
        phase = .loading
        let run = generation
        do {
            let item = try await source.item(id: itemID)
            guard run == generation else { return }
            self.item = item
            // The camera only makes sense with a model to place; otherwise the stand.
            phase = Self.firstPhase(for: item, arSupported: arSupported && item.modelFile != nil)
        } catch {
            guard run == generation else { return }
            retry = .load
            phase = Self.phase(for: error as? L21ShopFailure ?? .server, proof: nil)
        }
    }

    // MARK: account

    /// The account the page was loaded for (`Studio2Account.id()`); nil when signed out or none is registered.
    private(set) var account: String?
    /// Bumped on every restart: an answer to a request of the old account is dropped.
    private var generation = 0

    /// The account changed: forget the item, its find, the tick, the code and the attempt, then load again.
    func restart(for account: String?) {
        generation += 1
        self.account = account
        item = nil
        recordPlace = false
        code = ""
        wrongCode = nil
        codeWhy = .asked
        attempt = L21ShopAttempt()
        retry = .load
        busy = false
        confirmingDelete = false
        deleteFailed = false
        deleted = false
        phase = .loading
    }

    /// Remembers the account of the first load.
    func remember(account: String?) { self.account = account }

    static func firstPhase(for item: L21ShopItem, arSupported: Bool) -> L21ShopPhase {
        if let found = item.found { return .found(found) }
        switch item.availability {
        case .available: return arSupported ? .seeking(lowLight: false) : .stand(noAR: true)
        case .ended: return .ended
        case .notStarted, .hiddenNotNow: return .notNow
        case .notFindable: return .notHere
        }
    }

    /// The item page: found → the second form; not found → only the outline.
    static func itemPhase(for item: L21ShopItem) -> L21ShopPhase {
        if let found = item.found { return .found(found) }
        switch item.availability {
        case .ended: return .ended
        case .notStarted, .hiddenNotNow: return .notNow
        case .available, .notFindable: return item.locked ? .notNow : .notHere
        }
    }

    // MARK: camera and AR

    /// A late no to the camera only matters while the camera is in use; it never replaces the code page or an answer.
    func cameraRefused() {
        switch phase {
        case .seeking, .placed, .tooDark: phase = .noCamera
        default: break
        }
    }
    func tracking(lowLight: Bool) {
        if case let .seeking(now) = phase, now != lowLight { phase = .seeking(lowLight: lowLight) }
    }
    func lostInTheDark() { if case .seeking = phase { phase = .tooDark } }
    /// The object stands on a table. Placing it is never a proof.
    func placedOnTable() { if case .seeking = phase { phase = .placed } }
    func seekAgain() { phase = .seeking(lowLight: false) }
    /// 用相机找 on the code page: back to the camera.
    func useCamera() { if case .code = phase { phase = .seeking(lowLight: false) } }
    func showStand() { if phase == .placed { phase = .stand(noAR: false) } }
    func backToShop() { if phase == .stand(noAR: false) { phase = .placed } }
    /// The code page. From the menu or the camera pages the line stays empty; after a position that could not be
    /// used it says why.
    func openCode(_ why: L21ShopCodeWhy = .asked) {
        code = ""
        wrongCode = nil
        codeWhy = why == .wrong ? .asked : why
        phase = .code(codeWhy)
    }

    var codeReady: Bool {
        guard case let .code(why) = phase, why != .wrong else { return false }
        return L21ShopCode.isComplete(code) && !busy
    }
    /// How lit the dark object is on the code page: 0 … 1, one sixth per character.
    var codeLight: Double { Double(code.count) / Double(L21ShopCode.length) }

    // MARK: 收下

    /// 收下 with the position: the fix decides whether a position proof exists; without one the code is offered.
    func take(with fix: L21ShopFix) async {
        guard phase.canTake, !busy else { return }
        guard let proof = fix.proof else {
            openCode(.noLocation)
            return
        }
        let held = generation
        busy = true
        defer { if held == generation { busy = false } }
        await collect(proof)
    }

    /// 收下 on the code page.
    func takeWithCode() async {
        guard codeReady else { return }
        let held = generation
        busy = true
        defer { if held == generation { busy = false } }
        await collect(.code(code))
    }

    /// 重试. `position` reads a new position when the last attempt needs one.
    func retryNow(arSupported: Bool, position: @escaping () async -> L21ShopFix = { .unavailable }) async {
        guard !busy else { return }
        switch retry {
        case .load:
            let held = generation
            busy = true
            defer { if held == generation { busy = false } }
            await load(arSupported: arSupported)
        case let .resend(proof):
            let held = generation
            busy = true
            defer { if held == generation { busy = false } }
            await collect(proof)
        case let .again(code?):
            let held = generation
            busy = true
            defer { if held == generation { busy = false } }
            await collect(.code(code))
        case .again(code: nil):
            // An old position is never sent again: read a new one.
            let held = generation
            busy = true
            defer { if held == generation { busy = false } }
            guard let proof = await position().proof else {
                openCode(.noLocation)
                return
            }
            await collect(proof)
        case .delete:
            await deleteNow()
        }
    }

    /// Sends one attempt. Callers hold `busy`, so a second tap cannot send a second request.
    private func collect(_ proof: L21ShopProof) async {
        let requestID = attempt.begin(proof)
        // The tick only goes with a position; a code alone says nothing about where the person is.
        let keepPlace = recordPlace && !proof.isCode
        let run = generation
        do {
            let answer = try await source.collect(id: itemID, proof: proof, recordPlace: keepPlace, requestID: requestID)
            guard run == generation else { return }
            attempt.finish(unknown: false)
            phase = .found(answer.found)
            deleted = false
        } catch {
            guard run == generation else { return }
            let failure = error as? L21ShopFailure ?? .unknownResult
            attempt.finish(unknown: failure == .unknownResult)
            if failure == .unknownResult {
                retry = .resend(proof)
            } else if case let .code(typed) = proof {
                retry = .again(code: typed)
            } else {
                retry = .again(code: nil)
            }
            if case .code = proof, failure == .notAtShop || failure == .badRequest { wrongCode = code }
            let next = Self.phase(for: failure, proof: proof)
            if case let .code(why) = next, why != .wrong {
                openCode(why)
            } else {
                phase = next
            }
        }
    }

    /// Each answer that is not a yes, to its phase.
    static func phase(for failure: L21ShopFailure, proof: L21ShopProof?) -> L21ShopPhase {
        switch failure {
        case .notOpen: return .notOpen
        case .signedOut: return .signedOut
        case .notFound: return .gone
        case let .notAvailable(availability):
            switch availability {
            case .ended?: return .ended
            case .notStarted?, .hiddenNotNow?: return .notNow
            default: return .notHere
            }
        // A position outside the shop: not here. The same answer to a code means the code is not this shop's.
        case .notAtShop: return proof?.isCode == true ? .code(.wrong) : .notHere
        case .locationUnknown: return .code(.noLocation)
        case .badRequest: return proof?.isCode == true ? .code(.wrong) : .code(.noLocation)
        case .offline: return .offline
        case .rateLimited, .unknownResult, .server: return .noAnswer
        }
    }

    // MARK: delete

    /// ⋯ → 删除找到记录 only asks.
    func askDelete() {
        guard case .found = phase else { return }
        confirmingDelete = true
    }

    /// The person confirmed.
    func deleteNow() async {
        confirmingDelete = false
        guard case let .found(found) = phase, !busy else { return }
        let run = generation
        busy = true
        // A request of an old account never unlocks the new one.
        defer { if run == generation { busy = false } }
        do {
            try await source.deleteFind(findID: found.findID)
            guard run == generation else { return }
            deleted = true
            if let item {
                var gone = item
                gone.found = nil
                self.item = gone
                phase = Self.itemPhase(for: gone)
            } else {
                phase = .notHere
            }
        } catch {
            guard run == generation else { return }
            retry = .delete
            let failure = error as? L21ShopFailure ?? .server
            if failure == .notOpen || failure == .signedOut { phase = Self.phase(for: failure, proof: nil) }
            // Otherwise the record stays and the page says so (the view shows a short note).
            deleteFailed = true
        }
    }


    // MARK: item page and fallbacks

    /// The item page reads the item only; it never opens the camera.
    func loadItem() async {
        await load(arSupported: false)
        if let item, ![.notOpen, .signedOut, .offline, .noAnswer, .gone].contains(phase) { phase = Self.itemPhase(for: item) }
    }

    /// AR could not start (model or session): the stand without the camera.
    func showNoAR() {
        switch phase {
        case .seeking, .placed, .tooDark: phase = .stand(noAR: true)
        default: break
        }
    }

    // MARK: review states

    /// The route's state id for previews and the review host (Debug samples only).
    static func reviewPhase(_ state: String, item: L21ShopItem) -> L21ShopPhase {
        switch state {
        case "loading": .loading
        case "not-open": .notOpen
        case "offline": .offline
        case "no-answer": .noAnswer
        case "gone": .gone
        case "coaching": .seeking(lowLight: false)
        case "low-light": .seeking(lowLight: true)
        case "too-dark": .tooDark
        case "no-camera": .noCamera
        case "object": .stand(noAR: false)
        case "no-ar": .stand(noAR: true)
        case "code": .code(.asked)
        case "wrong-code": .code(.wrong)
        case "no-location": .code(.noLocation)
        case "not-here", "locked": .notHere
        case "hidden", "locked-hidden": .notNow
        case "ended": .ended
        case "collected", "already", "normal", "limited":
            item.found.map(L21ShopPhase.found) ?? .placed
        default: .placed // placed, consent
        }
    }

    /// Review only: opens a state directly.
    func review(_ state: String, item: L21ShopItem) {
        self.item = item
        phase = Self.reviewPhase(state, item: item)
        if state == "consent" { recordPlace = true }
        if state == "wrong-code" { code = "AB3C9E"; wrongCode = code; phase = .code(.wrong) }
    }

    /// Review only, item page: found states show the second form, the rest the outline.
    func reviewItem(_ state: String, item: L21ShopItem) {
        self.item = item
        switch state {
        case "loading": phase = .loading
        case "offline": phase = .offline
        case "no-answer": phase = .noAnswer
        case "gone": phase = .gone
        case "not-open": phase = .notOpen
        default: phase = Self.itemPhase(for: item)
        }
    }
}
