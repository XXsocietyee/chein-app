import SwiftUI

/// G5-kits: the wrong-answer micro cooldown (MP `pages/playkit/utils/mistake-cooldown.js`, wave2 「8 套玩法冷却提示」).
/// Starts only on a server-judged wrong answer, ticks once a second, clears on a correct answer, on hide and on
/// teardown. Enforcement is on the phone only; the server never refuses a submit during the cooldown.
@MainActor @Observable final class PlayKitCooldownTicker {
    private(set) var clock = PlayKitCooldownClock()
    @ObservationIgnored private var task: Task<Void, Never>?

    var left: Int { clock.left }
    var active: Bool { clock.active }

    func start(_ seconds: Int) {
        task?.cancel(); task = nil
        clock.start(seconds)
        guard clock.active else { return }
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { return }
                self.clock.tick()
                if !self.clock.active { self.task = nil; return }
            }
        }
    }

    /// r17 #9: the server's own cooldown, never shorter than one already running here.
    func adopt(_ serverSeconds: Int) {
        if serverSeconds > left { start(serverSeconds) }
    }

    func clear() {
        task?.cancel(); task = nil
        if clock.active || clock.total > 0 { clock.clear() }
    }
}

/// MP `.pk-cd`: a red notice line plus a thin bar that empties as the seconds run out.
/// qa and blindTaste say 作答, every other kit says 提交.
@MainActor struct PlayKitCooldownNotice: View {
    let clock: PlayKitCooldownClock
    var answer = false
    @QuestifyReduceMotion private var reduceMotion
    /// G8-kits: MP play-surface.wxss `.pk-cd` — pale red on dark skins, deep red on light skins (>= 7:1).
    @Environment(\.nativeGameSkin) private var skin
    private var light: Bool { skin?.colorScheme == .light }
    private var tone: Color { skin == nil ? CYColor.dangerText : CYGameCooldownPalette.text(light: light) }
    private var fill: Color { skin == nil ? CYColor.dangerText : CYGameCooldownPalette.fill(light: light) }
    private var base: Color { skin == nil ? CYColor.dangerText : CYGameCooldownPalette.base(light: light) }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            (answer ? Text("playkit.cooldown.noticeAnswer \(clock.left)") : Text("playkit.cooldown.noticeSubmit \(clock.left)"))
                .cyText(.bodyCompact)
                .foregroundStyle(tone)
                .fixedSize(horizontal: false, vertical: true)
            // The bar empties once a second (linear; Reduce Motion: it steps).
            ProgressView(value: Double(clock.percent), total: 100)
                .tint(fill)
                .animation(reduceMotion ? nil : CYMotion.second, value: clock.left)
                .accessibilityHidden(true)
        }
        .padding(CYSpacing.md)
        // §6.7: theme play cards carry no outline; the tinted fill alone marks the notice.
        .background(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).fill(base.opacity(light ? 0.12 : 0.16)))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("playkit.cooldown")
    }
}
