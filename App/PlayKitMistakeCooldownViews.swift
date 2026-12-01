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
    /// G8-kits: MP play-surface.wxss `.pk-cd` — pale red on dark skins, deep red #7B1212 on light skins (>= 7:1).
    @Environment(\.nativeGameSkin) private var skin
    private var light: Bool { skin?.colorScheme == .light }
    private var tone: Color { skin == nil ? CYColor.dangerText : light ? CYRGB(hex: 0x7B1212).swiftUIColor : CYRGB(hex: 0xFFD2D2).swiftUIColor }
    private var fill: Color { skin == nil ? CYColor.dangerText : light ? CYRGB(hex: 0x7B1212).swiftUIColor : CYRGB(hex: 0xFF7676).swiftUIColor }
    private var base: Color { skin == nil ? CYColor.dangerText : light ? CYRGB(hex: 0x7B1212).swiftUIColor : CYRGB(hex: 0xFF5C5C).swiftUIColor }

    var body: some View {
        VStack(alignment: .leading, spacing: CYSpacing.sm) {
            (answer ? Text("playkit.cooldown.noticeAnswer \(clock.left)") : Text("playkit.cooldown.noticeSubmit \(clock.left)"))
                .cyText(.bodyCompact)
                .foregroundStyle(tone)
                .fixedSize(horizontal: false, vertical: true)
            // The bar empties once a second (linear; Reduce Motion: it steps).
            ProgressView(value: Double(clock.percent), total: 100)
                .tint(fill)
                .animation(reduceMotion ? nil : .linear(duration: 1), value: clock.left)
                .accessibilityHidden(true)
        }
        .padding(CYSpacing.md)
        .background(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).fill(base.opacity(light ? 0.08 : 0.12)))
        .overlay(RoundedRectangle(cornerRadius: CYRadius.sm, style: .continuous).strokeBorder(base.opacity(0.28)))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityIdentifier("playkit.cooldown")
    }
}
