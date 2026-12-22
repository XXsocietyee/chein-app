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

    init(state: String, eventID: Int?) {
        self.eventID = eventID
        switch CheinData.source(LeadGroupSource.self, page: LeadGroupData.pageID) {
        case .live(let live):
            source = live
            fixedNow = nil
        case .sample:
            #if DEBUG
            source = LeadGroupSampleSource(state: state)
            fixedNow = LeadGroupSampleSource.now(for: state)
            if state == "last-count" { count = .end }
            #else
            source = nil
            fixedNow = nil
            #endif
        case .unavailable:
            source = nil
            fixedNow = nil
        }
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

    func load() async {
        guard let source else { phase = .notOpen; return }
        let id = eventID ?? (isSample ? 1 : nil)
        guard let id else { phase = .missingEvent; return }
        if evening == nil { phase = .loading }
        let result = await source.leadGroupEvening(eventID: id)
        switch result {
        case .loading:
            phase = .loading
        case .empty:
            phase = .failed
        case .loaded(let value):
            evening = value
            if !isSample { outbox = LeadGroupOutboxStore.read(eventID: id) }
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
            phase = .ready
            if !outbox.isEmpty { await flush() }
        case .failed(let message):
            // A failed reload keeps the evening the leader is working with.
            guard evening == nil else { return }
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
        guard !flushing, let source, let id = eventID ?? (isSample ? 1 : nil) else { return }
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
                offline = false
                await load()
                return
            default:
                offline = false
            }
        }
    }

    private func save() {
        guard let id = eventID, !isSample else { return }
        LeadGroupOutboxStore.write(outbox, eventID: id)
    }

    // MARK: stop first

    func sendStop() async {
        guard let source, let id = eventID ?? (isSample ? 1 : nil) else { stop = .failed; return }
        stop = .sending
        let item = LeadGroupEnvelope(id: UUID().uuidString, seq: 0, change: .stop)
        switch await source.leadGroupSend(eventID: id, item) {
        case .sent(let recipients):
            stop = .stopped(at: Self.clock(fixedNow), recipients: recipients)
        case .offline, .refused:
            stop = .failed
        }
    }

    /// 继续走: ends the stop. Returns whether it went out.
    func resume() async -> Bool {
        guard let source, let id = eventID ?? (isSample ? 1 : nil) else { return false }
        let item = LeadGroupEnvelope(id: UUID().uuidString, seq: 0, change: .resume)
        if case .sent = await source.leadGroupSend(eventID: id, item) {
            stop = .ready
            return true
        }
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

/// The outbox survives the app being closed: ids and counts only, never a name.
enum LeadGroupOutboxStore {
    static func key(_ eventID: Int) -> String { "lead-group.outbox.\(eventID)" }

    static func read(eventID: Int) -> LeadGroupOutbox {
        guard let data = UserDefaults.standard.data(forKey: key(eventID)),
              let box = try? JSONDecoder().decode(LeadGroupOutbox.self, from: data) else { return LeadGroupOutbox() }
        return box
    }

    static func write(_ box: LeadGroupOutbox, eventID: Int) {
        if box.isEmpty {
            UserDefaults.standard.removeObject(forKey: key(eventID))
        } else if let data = try? JSONEncoder().encode(box) {
            UserDefaults.standard.set(data, forKey: key(eventID))
        }
    }
}
