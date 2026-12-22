import CheinDesign
import CheinRoute
import Foundation
import SwiftUI

// MARK: - lead-group (带队) — page state
//
// One store for the page: the evening, the three counts, the checked-off steps, the outbox and the stop.
// Counts and checks change on the device at once; the outbox sends them later, once and in order.
// 原地等我 / 继续走 are never queued: a stop that arrives an hour late would be wrong, so a failed stop says so.

@MainActor final class LeadGroupStore: ObservableObject {
    enum Phase: Equatable {
        case loading
        case ready
        case signedOut
        case noPermission
        case notOpen
        case failed
        case missingEvent
    }

    @Published private(set) var phase: Phase = .loading
    @Published private(set) var evening: LeadGroupEvening?
    @Published private(set) var roll = LeadGroupRoll(people: [])
    @Published private(set) var done = 0
    @Published private(set) var outbox = LeadGroupOutbox()
    /// The last send found no network.
    @Published private(set) var offline = false
    @Published private(set) var stop: LeadGroupStopPhase = .ready
    @Published var count: LeadGroupCount = .gather

    let eventID: Int?
    /// Sample states read like the drawing; a live page follows the clock.
    let fixedNow: Int?
    private let source: LeadGroupSource?
    private var flushing = false
    private var reading = false
    private var loadedAccount: String?
    /// The id of a stop / resume not yet confirmed: a retry sends the same message.
    private var stopID: String?
    private var resumeID: String?
    /// A reload was asked for while changes were on their way.
    private var readAfterFlush = false

    /// The page's store: the registered source, the DEBUG sample, or none (not open).
    convenience init(state: String, eventID: Int?) {
        switch CheinData.source(LeadGroupSource.self, page: LeadGroupData.pageID) {
        case .live(let live):
            self.init(source: live, eventID: eventID, fixedNow: nil)
        case .sample:
            #if DEBUG
            self.init(source: LeadGroupSampleSource(state: state), eventID: eventID, fixedNow: LeadGroupSampleSource.now(for: state))
            if state == "last-count" { count = .end }
            #else
            self.init(source: nil, eventID: eventID, fixedNow: nil)
            #endif
        case .unavailable:
            self.init(source: nil, eventID: eventID, fixedNow: nil)
        }
    }

    init(source: LeadGroupSource?, eventID: Int?, fixedNow: Int?) {
        self.source = source
        self.eventID = eventID
        self.fixedNow = fixedNow
        if source == nil { phase = .notOpen }
    }

    var total: Int { roll.people.count }
    var isSample: Bool { fixedNow != nil }

    /// `第 3 站` for the middle count.
    func label(_ count: LeadGroupCount, lang: CheinLang) -> String {
        switch count {
        case .gather: return CheinCopy(zh: "集合", en: "Meet").text(lang)
        case .stop:
            let n = evening?.stopNumber ?? 0
            return n > 0 ? CheinCopy(zh: "第 \(n) 站", en: "Stop \(n)").text(lang) : CheinCopy(zh: "途中", en: "On the way").text(lang)
        case .end: return CheinCopy(zh: "散场", en: "End").text(lang)
        }
    }

    // MARK: load

    /// Once per page. Coming back from the roll call or the stop screen does not read again: a read that crosses a
    /// change on its way could put an older answer over it.
    func load() async {
        guard evening == nil, !reading else { return }
        await read()
        await flush()
    }

    /// 重试, or after a refused change. Never while a change is on its way: the flush reads when it is done.
    func reload() async {
        if flushing { readAfterFlush = true; return }
        await read()
        await flush()
    }

    var isFlushing: Bool { flushing }

    private func read() async {
        guard let source else { phase = .notOpen; return }
        let id = eventID ?? (isSample ? 1 : nil)
        guard let id else { phase = .missingEvent; return }
        let first = evening == nil
        if first { phase = .loading }
        reading = true
        defer { reading = false }
        let result = await source.leadGroupEvening(eventID: id)
        switch result {
        case .loading:
            if first { phase = .loading }
        case .empty:
            if first { phase = .failed }
        case .loaded(let value):
            evening = value
            if first {
                // The account the page belongs to, kept from its first read: if a different account signs in while the
                // page is open, this page's changes are neither filed nor sent under it.
                loadedAccount = source.leadGroupAccountID
                if !isSample { outbox = LeadGroupOutboxStore.read(account: loadedAccount, eventID: id) }
            }
            // What the server confirmed, then what the leader changed since and the server has not taken yet.
            var next = LeadGroupRoll(people: value.people, here: value.here)
            var checked = min(max(0, value.done), value.steps.count)
            for item in outbox.pending {
                next.apply(item.change)
                if case .step(let stepID, let isDone) = item.change, let i = value.steps.firstIndex(where: { $0.id == stepID }) {
                    checked = isDone ? max(checked, i + 1) : min(checked, i)
                }
            }
            roll = next
            done = checked
            // A stop that is still on (also after the app was closed) is shown as stopped.
            if let at = value.stoppedAt, case .ready = stop {
                stop = .stopped(at: Self.clock(LeadGroupClock.minutes(of: at)), recipients: nil)
            }
            phase = .ready
        case .failed(let message):
            // A failed reload keeps the evening the leader is working with.
            guard first else { return }
            switch message {
            case LeadGroupMessage.signedOut: phase = .signedOut
            case LeadGroupMessage.notOpen: phase = .notOpen
            case L09LoadMessage.noPermission: phase = .noPermission
            case L09LoadMessage.missingParam: phase = .missingEvent
            default: phase = .failed
            }
        }
    }

    // MARK: roll call

    func toggle(_ person: LeadGroupPerson) {
        let here = roll.toggle(person.id, in: count)
        record(.mark(count: count, personID: person.id, here: here))
    }

    func reset() {
        roll.reset(count)
        record(.reset(count: count))
    }

    /// The count is finished (everybody here, or with a reason): record it and check its step off.
    func finish(reason: LeadGroupLeaveReason?) {
        record(.countDone(count: count, present: roll.present(count), total: total, reason: reason))
        if let index = evening?.steps.firstIndex(where: { $0.count == count }), index >= done {
            for step in (evening?.steps ?? [])[done...index] { record(.step(stepID: step.id, done: true)) }
            done = index + 1
        }
    }

    /// The count the 点名 button opens: the next step that is a count, else the last one.
    func nextCount() -> LeadGroupCount {
        let steps = evening?.steps ?? []
        return steps.dropFirst(done).first { $0.count != nil }?.count ?? .end
    }

    // MARK: the evening

    func tap(step index: Int) {
        guard let steps = evening?.steps, steps.indices.contains(index) else { return }
        let next = LeadGroupClock.tap(index, done: done)
        let range = next > done ? done..<next : next..<done
        for i in range { record(.step(stepID: steps[i].id, done: next > done)) }
        done = next
    }

    func minutesLeft(now: Int) -> Int? {
        guard let steps = evening?.steps, done < steps.count, let at = LeadGroupClock.minutes(steps[done].at) else { return nil }
        return LeadGroupClock.minutesLeft(now: now, at: at)
    }

    // MARK: outbox

    private func record(_ change: LeadGroupChange) {
        outbox.add(change)
        save()
        Task { await flush() }
    }

    func flush() async {
        guard !flushing, !reading, accountUnchanged, let source, let id = eventID ?? (isSample ? 1 : nil) else { return }
        flushing = true
        defer { flushing = false }
        // Changes made while a round was on the way wait behind it, then go in the next round.
        while !outbox.isEmpty {
            let (delivered, last) = await LeadGroupFlush.run(outbox) { item in
                await source.leadGroupSend(eventID: id, item)
            }
            for item in delivered { outbox.delivered(item) }
            save()
            switch last {
            case .offline?:
                offline = true
                return
            case .refused?:
                // The refused change is dropped. Nothing is on its way now, so the read cannot cross a change;
                // then the remaining changes go on in order instead of waiting for the next tap.
                offline = false
                readAfterFlush = false
                await read()
            default:
                offline = false
            }
        }
        if readAfterFlush {
            readAfterFlush = false
            await read()
        }
    }

    private func save() {
        guard let id = eventID, !isSample, accountUnchanged else { return }
        LeadGroupOutboxStore.write(outbox, account: loadedAccount, eventID: id)
    }

    /// The signed-in account is still the one the page loaded with.
    var accountUnchanged: Bool { source?.leadGroupAccountID == loadedAccount }

    // MARK: stop first

    /// 请原地等待 (the stop message). 重试 sends the same message (same id) until the server confirms it, so a first try that arrived but
    /// whose answer was lost is not delivered twice.
    func sendStop() async {
        guard stop != .sending else { return }
        guard let source, let id = eventID ?? (isSample ? 1 : nil) else { stop = .failed; return }
        stop = .sending
        let messageID = stopID ?? UUID().uuidString
        stopID = messageID
        switch await source.leadGroupSend(eventID: id, LeadGroupEnvelope(id: messageID, seq: 0, change: .stop)) {
        case .sent(let recipients):
            stopID = nil
            stop = .stopped(at: Self.clock(fixedNow), recipients: recipients)
        case .offline:
            stop = .failed
        case .refused:
            stopID = nil
            stop = .failed
        }
    }

    /// 继续走: ends the stop. Returns whether it went out. A retry keeps the same id, like the stop.
    func resume() async -> Bool {
        guard let source, let id = eventID ?? (isSample ? 1 : nil) else { return false }
        let messageID = resumeID ?? UUID().uuidString
        resumeID = messageID
        switch await source.leadGroupSend(eventID: id, LeadGroupEnvelope(id: messageID, seq: 0, change: .resume)) {
        case .sent:
            resumeID = nil
            stop = .ready
            return true
        case .offline:
            return false
        case .refused:
            resumeID = nil
            return false
        }
    }

    /// 原地等我 is on: the group is waiting for the leader.
    var isStopped: Bool {
        if case .stopped = stop { return true }
        return false
    }

    func clearFailedStop() {
        if stop == .failed { stop = .ready }
    }

    private static func clock(_ fixed: Int?) -> String {
        let m = fixed ?? LeadGroupClock.minutes(of: Date())
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    #if DEBUG
    /// Sample states that open on the stop screen start there.
    func preset(state: String) {
        if state == "stopped" { stop = .stopped(at: "19:52", recipients: total) }
        if state == "stop-failed" { stop = .failed }
    }
    #endif
}

/// The outbox survives the app being closed: ids and counts only, never a name. It is kept per account and event,
/// so the next person signed in on this phone never sends someone else's changes, and nothing is stored without an
/// account. The app removes every entry at sign-out only (`clearAll`, or the same prefix). An expired session keeps
/// them: the key carries the account, so nobody else can read or send them, and when the same person signs in again
/// they are read and sent as after a restart. A sign-in that runs out mid-evening must not lose the leader's counts.
public enum LeadGroupOutboxStore {
    /// Every key starts with this. `App/AppSession.swift` clears by it at sign-out; a test pins it.
    public static let prefix = "lead-group.outbox."

    static func key(account: String, eventID: Int) -> String { "\(prefix)\(account).\(eventID)" }

    static func read(account: String?, eventID: Int, defaults: UserDefaults = .standard) -> LeadGroupOutbox {
        guard let account, !account.isEmpty,
              let data = defaults.data(forKey: key(account: account, eventID: eventID)),
              let box = try? JSONDecoder().decode(LeadGroupOutbox.self, from: data) else { return LeadGroupOutbox() }
        return box
    }

    static func write(_ box: LeadGroupOutbox, account: String?, eventID: Int, defaults: UserDefaults = .standard) {
        guard let account, !account.isEmpty else { return }
        let key = key(account: account, eventID: eventID)
        if box.isEmpty {
            defaults.removeObject(forKey: key)
        } else if let data = try? JSONEncoder().encode(box) {
            defaults.set(data, forKey: key)
        }
    }

    /// Sign-out and account deletion: every waiting change of every account and event is gone.
    public static func clearAll(defaults: UserDefaults = .standard) {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(prefix) {
            defaults.removeObject(forKey: key)
        }
    }
}
