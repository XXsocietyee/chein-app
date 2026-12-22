import SwiftUI

extension StudioStory.Style {
    var studioLook: CYThemeLook {
        switch self {
        case .paper: CYThemeLook(style: .paper, palette: .white)
        case .cyber: CYThemeLook(style: .cyber)
        case .stardust: CYThemeLook(style: .stardust)
        case .survival: CYThemeLook(style: .survival)
        }
    }
}

/// Every editor kind must have a built-in player. Unknown kinds cannot advance.
@MainActor struct StudioKitPlayer: View {
    let board: StudioKitBoard
    let submit: ([String]) -> Void

    @Environment(\.cyThemeLook) private var look

    // Controls use tint. Several board marks and selected cards resolve Color.accentColor
    // independently, so scope both to the same accessible token without changing font scaling.
    var body: some View {
        if let look {
            let accent = look.colors.readableAccent.swiftUIColor
            game.tint(accent).accentColor(accent)
        } else {
            game
        }
    }

    @ViewBuilder private var game: some View {
        if let kind = StudioKitEditorKind(rawValue: board.kind),
           StudioKitProjection.valid(board, prompt: board.prompt) {
            switch kind {
            case .qa, .predict, .trueFalse, .branch, .profile, .estimate, .typeIn, .note, .diyName:
                StudioKitWords(board: board, submit: submit)
            case .sort, .silentOrder, .match, .classify, .compare, .pricePair, .barter:
                StudioKitReasoning(board: board, submit: submit)
            case .coinFlip, .diceRoll, .random, .reaction, .ballShake, .quietHold, .countdown, .stopwatch:
                StudioKitAction(board: board, submit: submit)
            case .imageGuess, .jigsaw, .scratchCard, .hiddenObject, .bingo, .hangman:
                StudioKitVisual(board: board, submit: submit)
            case .musicCorner, .mixer, .shout, .blindTaste, .slowTask, .dailySign, .timeWindow:
                StudioKitRhythm(board: board, submit: submit)
            case .steps, .walk, .photoCheck, .scan, .compass:
                StudioKitField(board: board, submit: submit)
            }
        } else {
            Text("暂不支持这份互动，请刷新或升级 App。")
        }
    }
}
