#if canImport(UIKit)
import SwiftUI

private extension SRDuelVerdictInput {
    /// 这一下演完还能不能重掷。
    var asksAgain: Bool { receipt.canReroll && !receipt.rerolled }
}

/// 把输赢那一层（SRWinStage）接到较量要的口子（SRDuelVerdict）上，两边都不用改。
@MainActor final class SRRunVerdict: SRDuelVerdict {
    let win: SRWinStage
    private weak var rival: SRDieRivalController?
    private var isOut = false, asksAgain = false

    init(win: SRWinStage, dice: SRDieStage, pet: any DGPetHandle, feel: (any DGFeelSink)?) {
        self.win = win; rival = dice.rival
        win.die = dice.player; win.rival = dice.rival; win.pet = pet; win.feel = feel
    }

    func play(_ input: SRDuelVerdictInput) async {
        relight()
        win.reduced = input.reduced
        isOut = input.receipt.passed; asksAgain = input.asksAgain
        await win.play(receipt: input.receipt, need: input.need, kind: input.kind, elapsed: input.elapsed, canReroll: input.asksAgain)
    }

    /// 点一下往下走。光还没放开的时候不收，由输赢那一层自己把关。
    func hurry() { win.tap() }

    /// 开局赢了以后还有两屏，网页里它那颗一直是灭的，所以这里不点亮；要重掷才点。
    func leave() {
        if asksAgain { relight() }
        // 收光要 0.3 秒，较量不等它；已经离开画面时它立刻收完。
        Task { [win] in await win.leave() }
    }

    /// 赢了那一下它那颗是压灭的，下一次比以前重新亮起来。
    private func relight() {
        guard isOut else { return }
        isOut = false
        rival?.light(.none)
    }
}
#endif
