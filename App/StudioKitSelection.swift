import SwiftUI

/// Indices on one server-issued board. No free-form input, permission, clock, measured
/// action, review confirmation or submission can be restored by this type.
enum StudioKitSelection: Codable, Equatable {
    case choice(Int)
    case archive(Int)
    case reasoning(StudioKitReasoningRound.Selection, Int?)
    case levels([Int: Int])
    case reviewed(Set<Int>, Int?)
    case tiles([Int])
    case marked(Set<Int>)
    case letters([Int])

    func fits(_ board: StudioKitBoard) -> Bool {
        let range = board.cards.indices
        switch (board.kind, self) {
        case (_, .choice(let i)) where ["qa", "trueFalse", "predict", "branch", "profile", "hiddenObject"].contains(board.kind):
            return range.contains(i)
        case ("timeWindow", .archive(let i)):
            return (2...3).contains(i) && StudioKitRhythmGame(board) != nil
        case (_, .archive(let i)):
            return StudioKitFieldMode(board: board)?.archiveAnswer(index: i) != nil
        case (_, .reasoning):
            return StudioKitReasoningRound(board: board, restoring: self) != nil
        case ("mixer", .levels(let values)):
            return !values.isEmpty && values.allSatisfy { range.contains($0.key) && (0...3).contains($0.value) }
        case (_, .reviewed(let seen, let selected)) where board.kind == "musicCorner" || board.kind == "blindTaste":
            return !seen.isEmpty && seen.isSubset(of: range) && (selected.map { range.contains($0) } ?? true)
        case ("imageGuess", .reviewed(let seen, let selected)):
            return !seen.isEmpty && seen.isSubset(of: 0..<9) && (selected.map { $0 > 0 && range.contains($0) } ?? true)
        case ("jigsaw", .tiles(let pieces)):
            return pieces.count == 9 && Set(pieces) == Set(0..<9)
        case ("bingo", .marked(let values)):
            return (1...3).contains(values.count) && values.isSubset(of: range)
        case ("hangman", .letters(let values)):
            return !values.isEmpty && values.count <= board.number && values.allSatisfy { range.contains($0) }
        default: return false
        }
    }
}

private struct StudioKitSelectionKey: EnvironmentKey {
    static let defaultValue: Binding<StudioKitSelection?>? = nil
}

extension EnvironmentValues {
    var studioKitSelection: Binding<StudioKitSelection?>? {
        get { self[StudioKitSelectionKey.self] }
        set { self[StudioKitSelectionKey.self] = newValue }
    }
}

private struct StudioKitSelectionObserver: ViewModifier {
    @Environment(\.studioKitSelection) private var selection
    @State private var visible = false
    let value: StudioKitSelection?
    let restore: (StudioKitSelection) -> Void

    func body(content: Content) -> some View {
        content.onAppear {
            if let saved = selection?.wrappedValue { restore(saved) }
            visible = true
        }
        .onChange(of: value) { _, updated in
            guard visible, let selection, selection.wrappedValue != updated else { return }
            selection.wrappedValue = updated
        }
        .onDisappear { visible = false }
    }
}

extension View {
    func studioKitSelection(_ value: StudioKitSelection?, restore: @escaping (StudioKitSelection) -> Void) -> some View {
        modifier(StudioKitSelectionObserver(value: value, restore: restore))
    }
}
