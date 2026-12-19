import CheinDesign
import SwiftUI

struct V4TeamJoinedMoment: View {
    @Environment(\.cheinLang) private var lang
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var avatarSide: CGFloat = 56
    @State private var playToken = 0
    @State private var skipToken = 0
    @State private var joined = false
    @State private var successTick = 0
    @State private var runID = UUID()

    var body: some View {
        VStack(spacing: CheinSpace.sectionTop) {
            Spacer(minLength: CheinSpace.cardGap)
            teamCard
            Text(joined ? V4MomentsCopy.teamJoined.text(lang) : V4MomentsCopy.teamTitle.text(lang))
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)
                .contentTransition(.opacity)
            Spacer(minLength: CheinSpace.cardGap)
        }
        .padding(.horizontal, CheinSpace.side)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .v4MomentChrome(
            title: V4MomentsCopy.team.text(lang),
            playToken: $playToken,
            skipToken: $skipToken,
            lang: lang
        )
        .sensoryFeedback(.success, trigger: successTick)
        .accessibilityIdentifier("v4.moments.team.stage")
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

    private var teamCard: some View {
        VStack(spacing: CheinSpace.cardGap) {
            Text(V4MomentsCopy.teamTitle.text(lang))
                .font(.headline)
                .foregroundStyle(.primary)
            HStack(spacing: joined ? -8 : 28) {
                avatar(V4MomentsCopy.memberA, tint: Color.accentColor, from: CGSize(width: -140, height: -80), isYou: false)
                avatar(V4MomentsCopy.memberB, tint: CheinColor.accent, from: CGSize(width: 140, height: -90), isYou: false)
                avatar(V4MomentsCopy.memberC, tint: CheinColor.success, from: CGSize(width: -120, height: 110), isYou: false)
                avatar(V4MomentsCopy.you, tint: CheinColor.warning, from: CGSize(width: 130, height: 120), isYou: true)
            }
            .frame(minHeight: avatarSide + 8)
            Text(joined ? "4/4" : "3/4")
                .font(.largeTitle.weight(.bold))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(.primary)
        }
        .padding(CheinSpace.side)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: CheinRadius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(V4MomentsCopy.teamTitle.text(lang)), \(joined ? "4/4" : "3/4")")
    }

    private func avatar(_ name: CheinCopy, tint: Color, from: CGSize, isYou: Bool) -> some View {
        Text(name.text(lang))
            .font(.headline)
            .foregroundStyle(CheinColor.primaryFill)
            .frame(width: avatarSide, height: avatarSide)
            .background(tint, in: Circle())
            .overlay(Circle().strokeBorder(Color(.secondarySystemGroupedBackground), lineWidth: 2))
            .offset(joined || reduceMotion ? .zero : from)
            .opacity(joined || !isYou ? 1 : 0)
            .accessibilityLabel(name.text(lang))
    }

    @MainActor
    private func play() async {
        let token = runID
        joined = false
        if reduceMotion {
            withAnimation(V4MomentsMotion.fade) { settleNow() }
            successTick += 1
            return
        }
        try? await Task.sleep(for: .milliseconds(180))
        guard token == runID else { return }
        withAnimation(CheinMotion.pop) { joined = true }
        successTick += 1
    }

    private func settleNow() {
        joined = true
    }
}
