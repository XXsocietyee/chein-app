#if canImport(UIKit)
import CheinDesign
import SRCore
import SRSkins
import SwiftUI

/// 占位：等 app-dice 的整场画面。先让一局走得通：掷、分点、重掷、定下来，每一步都问服务器。
/// 杀掉重进也从断的地方接着：该问的只看 `run`，自己不记。
struct StoryHostDuel: View {
    let spot: RollSpot, run: RunState?, look: Look, palette: Palette, pet: Pet, busy: Bool, failed: Bool
    /// 发一件事，回来的是服务器的新状态。
    let send: (RunAct) async -> RunState?, reload: () async -> Void, onClose: () -> Void

    private var die: DieResult? { run?.die(spot) }
    private var skin: Skin { .of(look, palette) }

    var body: some View {
        VStack(spacing: 28) {
            Text(die.map { "\($0.kind == .start ? $0.n : $0.total)" } ?? "?")
                .font(.system(size: 96, weight: .bold)).foregroundStyle(Color(skin.ink))
                .accessibilityLabel(die.map { "掷出 \($0.kind == .start ? $0.n : $0.total)，\($0.ok ? "过了" : "没过")" } ?? "还没掷")
            if busy { ProgressView().tint(Color(skin.ink)) }
            else if failed { button("再试一次") { await reload() } }
            else if let die {
                if spot == .start, run?.phase == .points, let deal = run?.suggest {
                    Text("生命 \(deal.hp)　体力 \(deal.sta)　幸运 \(deal.luck)").font(.title3).foregroundStyle(Color(skin.ink))
                    button("就这样分") { if await send(.points(deal))?.phase != .points { onClose() } }
                } else if die.canReroll {
                    button("再掷一次") { _ = await send(.reroll(spot)) }
                    button("就这个数") { _ = await send(.accept(spot)) }
                } else { button("继续") { onClose() } }
            } else {
                button("掷") { _ = await send(spot == .start ? .start(pet: pet) : .roll(spot)) }
                Button("先不掷", action: onClose).font(.callout).foregroundStyle(Color(skin.dim)).frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func button(_ title: String, _ act: @escaping () async -> Void) -> some View {
        Button { Task { await act() } } label: {
            Text(title).font(.body.weight(.semibold)).foregroundStyle(Color(skin.primary.ink)).frame(maxWidth: 240, minHeight: 50).background(Color(skin.primary.fill), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
#endif
