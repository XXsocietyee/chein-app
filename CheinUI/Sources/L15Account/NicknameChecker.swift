import Combine
import Foundation

/// The nickname check of 编辑资料 while the player types: one question after a short pause, and only the answer to the
/// text that stands in the field counts. A failed check says nothing about the name, so it never blocks 保存.
@MainActor final class NicknameChecker: ObservableObject {
    enum State: Equatable {
        case idle, checking, available, taken, invalid, failed
    }

    /// The server's two reads. Without them (nil) nothing is asked and nothing is shown.
    struct Reads {
        let check: @MainActor (String) async -> L15ANicknameCheck
        let suggest: @MainActor (String, Int?) async -> L15ANicknameSuggestions?
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var suggestions: [String] = []
    @Published private(set) var suggesting = false
    /// The text `state` speaks about.
    private(set) var name = ""
    private var cursor: Int?
    /// Counts the texts: an answer that belongs to an earlier one is dropped.
    private var run = 0
    private var task: Task<Void, Never>?
    private let pause: Duration

    init(pause: Duration = .milliseconds(400)) {
        self.pause = pause
    }

    /// `reads == nil`: this text needs no answer (the player's own name, or one that breaks the local rules).
    func typed(_ text: String, reads: Reads?) {
        guard text != name else { return }
        restart(text, reads == nil ? .idle : .checking)
        if let reads { ask(reads, after: pause) }
    }

    func recheck(reads: Reads?) {
        guard state == .failed, let reads else { return }
        restart(name, .checking)
        ask(reads, after: .zero)
    }

    /// 保存 was refused because another player has the name.
    func refused(_ text: String, reads: Reads?) {
        restart(text, .taken)
        guard let reads else { return }
        let asked = run
        task = Task { [weak self] in _ = await self?.suggest(asked, reads) }
    }

    /// One of the server's own suggestions: free when it was offered.
    func picked(_ text: String) {
        restart(text, .available)
    }

    /// 换一批. False when no other names came; the ones shown stay.
    func more(reads: Reads?) async -> Bool {
        guard state == .taken, !suggesting, let reads else { return true }
        return await suggest(run, reads)
    }

    /// The page has left the screen.
    func stop() {
        run += 1
        task?.cancel()
        task = nil
        suggesting = false
        guard state == .checking else { return }
        state = .idle
        name = ""
    }

    private func restart(_ text: String, _ next: State) {
        run += 1
        task?.cancel()
        task = nil
        name = text
        cursor = nil
        suggestions = []
        suggesting = false
        state = next
    }

    private func ask(_ reads: Reads, after pause: Duration) {
        let asked = run
        let text = name
        task = Task { [weak self] in
            if pause > .zero { try? await Task.sleep(for: pause) }
            guard let self, self.run == asked else { return }
            let answer: L15ANicknameCheck = await reads.check(text)
            guard self.run == asked else { return }
            switch answer {
            case .available: self.state = .available
            case .invalid: self.state = .invalid
            case .failed: self.state = .failed
            case .taken:
                self.state = .taken
                _ = await self.suggest(asked, reads)
            }
        }
    }

    private func suggest(_ asked: Int, _ reads: Reads) async -> Bool {
        guard run == asked else { return true }
        suggesting = true
        let batch: L15ANicknameSuggestions? = await reads.suggest(name, cursor)
        guard run == asked else { return true }
        suggesting = false
        guard let batch, !batch.names.isEmpty else { return false }
        suggestions = batch.names
        cursor = batch.cursor
        return true
    }
}
