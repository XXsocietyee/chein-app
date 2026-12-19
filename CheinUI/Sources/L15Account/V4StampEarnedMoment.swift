import CheinDesign
import SwiftUI

struct V4StampEarnedMoment: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var badgeSide: CGFloat = 168
    @State private var playToken = 0
    @State private var skipToken = 0
    @State private var dropped = false
    @State private var sealed = false
    @State private var bled = false
    @State private var impactTick = 0
    @State private var successTick = 0
    @State private var runID = UUID()

    var body: some View {
        VStack(spacing: CheinSpace.sectionTop) {
            Spacer(minLength: CheinSpace.cardGap)
            badge
            VStack(spacing: CheinSpace.titleToContent / 4) {
                Text(V4MomentsCopy.stampTitle.text(lang))
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
                Text(V4MomentsCopy.stampPlace.text(lang))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .opacity(sealed ? 1 : 0)
            Spacer(minLength: CheinSpace.cardGap)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .v4MomentChrome(
            title: V4MomentsCopy.stamp.text(lang),
            playToken: $playToken,
            skipToken: $skipToken,
            lang: lang
        )
        .sensoryFeedback(.impact(weight: .medium), trigger: impactTick)
        .sensoryFeedback(.success, trigger: successTick)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("v4.moments.stamp.stage")
        .task { await play() }
        .onChange(of: playToken) { _, _ in
            runID = UUID()
            Task { await play() }
        }
        .onChange(of: skipToken) { _, _ in
            runID = UUID()
            settleNow()
        }
    }

    private var badge: some View {
        ZStack {
            Circle()
                .fill(Color(.secondarySystemGroupedBackground))
                .overlay {
                    Circle().strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 3)
                }
            Image(systemName: "building.columns.fill")
                .font(.largeTitle)
                .foregroundStyle(.primary)
                .symbolEffect(.bounce, value: sealed && !reduceMotion)
            seal
                .scaleEffect(sealed ? 1 : 1.35)
                .opacity(sealed ? 1 : 0)
                .rotationEffect(.degrees(sealed ? -8 : -18))
        }
        .frame(width: badgeSide, height: badgeSide)
        .offset(y: dropped ? 0 : -220)
        .opacity(dropped ? 1 : 0)
        .accessibilityLabel(V4MomentsCopy.stampTitle.text(lang))
    }

    private var seal: some View {
        RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous)
            .fill(CheinColor.sealInk)
            .overlay {
                RoundedRectangle(cornerRadius: CheinRadius.card - 5, style: .continuous)
                    .strokeBorder(CheinColor.primaryFill, lineWidth: 4)
                    .padding(5)
            }
            .overlay {
                Text(V4MomentsCopy.stampGlyph.text(lang))
                    .font(.largeTitle.weight(.bold))
                    .fontDesign(.serif)
                    .foregroundStyle(CheinColor.primaryFill)
            }
            .overlay {
                Circle()
                    .fill(CheinColor.sealInk.opacity(bled ? 0 : 0.35))
                    .scaleEffect(bled ? 1.7 : 0.6)
                    .opacity(sealed ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .frame(width: badgeSide * 0.52, height: badgeSide * 0.52)
            .offset(x: badgeSide * 0.28, y: badgeSide * 0.28)
    }

    @MainActor
    private func play() async {
        let token = runID
        dropped = false
        sealed = false
        bled = false
        if reduceMotion {
            withAnimation(V4MomentsMotion.fade) { settleNow() }
            successTick += 1
            return
        }
        withAnimation(CheinMotion.pop) { dropped = true }
        try? await Task.sleep(for: .milliseconds(380))
        guard token == runID else { return }
        impactTick += 1
        withAnimation(CheinMotion.pop) { sealed = true }
        try? await Task.sleep(for: .milliseconds(160))
        guard token == runID else { return }
        withAnimation(CheinMotion.sheet) { bled = true }
        successTick += 1
    }

    private func settleNow() {
        dropped = true
        sealed = true
        bled = true
    }
}
