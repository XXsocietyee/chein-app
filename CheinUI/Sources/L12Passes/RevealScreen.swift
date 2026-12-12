import CheinDesign
import SwiftUI

struct PassRevealScreen: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var session: L12Session
    let state: String
    let showsBack: Bool
    @State private var settled = false
    @State private var showSkip = false

    private var active: Bool { state == "active" }

    var body: some View {
        L12Nav(title: "", showsBack: showsBack, clear: state != "merchant") {
            if state == "merchant" {
                L12Status(symbol: "lock", title: L12Copy.merchantNone.text(lang))
            } else {
                stage
            }
        }
        .task(id: state) { await play() }
    }

    private var stage: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: CheinSpace.side) {
                Spacer(minLength: L12Metric.none)
                Image(systemName: "key.fill")
                    .font(.chein(.largeTitle))
                    .foregroundStyle(CheinColor.warning)
                    .frame(width: L12Metric.hero, height: L12Metric.hero)
                    .accessibilityHidden(true)
                Spacer(minLength: L12Metric.none)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(spacing: CheinSpace.side) {
                Text(active ? L12Copy.passActive.text(lang) : L12Copy.passSpaced.text(lang))
                    .font(.chein(.footnote, weight: .semibold))
                    .foregroundStyle(CheinColor.warning)
                Text(active ? L12Copy.allPlayable.text(lang) : L12Copy.winKey.text(lang))
                    .font(.chein(.title1, weight: .bold))
                    .foregroundStyle(CheinColor.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text(active ? L12Copy.untilDec29.text(lang) : L12Copy.holdPass.text(lang))
                    .font(.chein(.body))
                    .foregroundStyle(CheinColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                CheinButton(active ? L12Copy.openLibrary.text(lang) : L12Copy.start.text(lang)) {
                    session.open(active ? "market-library" : "market-membership")
                }
            }
            .padding(CheinSpace.side)
            .opacity(Double(settled ? CGFloat(1) : L12Metric.none))
            .animation(CheinMotion.pop, value: settled)
            if showSkip && !settled {
                VStack {
                    HStack {
                        Spacer(minLength: L12Metric.none)
                        Button {
                            settle()
                        } label: {
                            Text(L12Copy.skip.text(lang))
                                .font(.chein(.body, weight: .semibold))
                                .foregroundStyle(CheinColor.textPrimary)
                                .frame(minWidth: CheinHit.minimum, minHeight: CheinHit.minimum)
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: L12Metric.none)
                }
                .padding(CheinSpace.side)
            }
        }
    }

    private func play() async {
        if state == "merchant" { return }
        if active || reduceMotion {
            settled = true
            return
        }
        try? await Task.sleep(nanoseconds: 600_000_000)
        guard !Task.isCancelled else { return }
        showSkip = true
        try? await Task.sleep(nanoseconds: 3_400_000_000)
        guard !Task.isCancelled else { return }
        settle()
    }

    private func settle() {
        showSkip = false
        withAnimation(CheinMotion.pop) {
            settled = true
        }
    }
}
