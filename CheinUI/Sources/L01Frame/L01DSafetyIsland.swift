import CheinAssets
import CheinDesign
import SwiftUI

/// safety.js `P.island.notify(...)` after 开始共享: an island-style banner (app · avatar · title · body) that drops from the top,
/// stays 4 s, and dismisses on tap or upward swipe.
struct L01DIslandBanner: View {
    let avatar: String?
    let title: CheinCopy
    let detail: CheinCopy
    @Binding var shown: Bool
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var drag: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            if shown {
                HStack(spacing: CheinRadius.s) {
                    Group {
                        if let avatar {
                            CheinPicture(avatar)
                        } else {
                            CheinColor.sealInk
                        }
                    }
                    .frame(width: CheinSpace.hit - 4, height: CheinSpace.hit - 4)
                    .clipShape(Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        L01Text(CheinCopy(zh: "夜行安全", en: "Night Walk Safety"))
                            .font(.chein(.caption, weight: .semibold))
                            .foregroundStyle(CheinColor.textTertiary)
                        L01Text(title)
                            .font(.chein(.subhead, weight: .semibold))
                            .foregroundStyle(CheinColor.textPrimary)
                        L01Text(detail)
                            .font(.chein(.footnote))
                            .foregroundStyle(CheinColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(CheinRadius.s + 2)
                .background(CheinColor.ground, in: CheinRadius.continuous(CheinRadius.card + CheinRadius.xs))
                .shadow(color: CheinColor.ground.opacity(0.5), radius: CheinRadius.m, y: CheinRadius.xs)
                .padding(.horizontal, CheinRadius.s)
                .offset(y: min(0, drag))
                .gesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged { drag = $0.translation.height }
                        .onEnded { value in
                            if value.translation.height < -24 || value.predictedEndTranslation.height < -60 {
                                dismiss()
                            } else {
                                withAnimation(reduce ? nil : CheinMotion.pop) { drag = 0 }
                            }
                        }
                )
                .onTapGesture { dismiss() }
                .transition(.move(edge: .top).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .task {
                    try? await Task.sleep(nanoseconds: 4_000_000_000)
                    guard !Task.isCancelled else { return }
                    dismiss()
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, CheinRadius.xs)
        .animation(reduce ? nil : CheinMotion.pop, value: shown)
    }

    private func dismiss() {
        withAnimation(reduce ? nil : CheinMotion.pop) { shown = false }
        drag = 0
    }
}

/// `.sfy-live`: the blue capsule by the clock while a live route is shared (spring in, 2.4 s pulse; still under Reduce Motion).
struct L01DLiveCapsule: View {
    let on: Bool
    let action: () -> Void
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        Button(action: action) {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduce || !on)) { context in
                let k: Double = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
                Capsule()
                    .fill(CheinColor.accent)
                    .overlay(alignment: .trailing) {
                        Image(systemName: "location.north.fill")
                            .font(.chein(.caption, weight: .bold))
                            .foregroundStyle(CheinColor.primaryText)
                            .padding(.trailing, 7)
                    }
                    .background(
                        Capsule()
                            .stroke(CheinColor.accent.opacity(reduce ? 0 : 0.5 * (1 - k)), lineWidth: reduce ? 0 : 10 * k)
                    )
            }
            .frame(width: 82, height: 27)
            .frame(minHeight: CheinHit.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .scaleEffect(on ? 1 : 0.6)
        .opacity(on ? 1 : 0)
        .allowsHitTesting(on)
        .animation(reduce ? nil : CheinMotion.pop, value: on)
        .accessibilityLabel(Text(CheinCopy(zh: "正在共享实时路线，点按管理", en: "Sharing your live route. Tap to manage").text(lang)))
    }
}
