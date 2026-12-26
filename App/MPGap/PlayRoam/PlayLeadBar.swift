import SwiftUI

/// mp-journey r3: MP `pages/play/index` top stack 带领行进条 (`.leadbar`) and its retry twin (`.leadbar-retry`).
/// In progress: 到场 n/N 人 · chapter, then 队长带领中 · 工具在更多 (leader) or 队长带队中; ended: 本场已结束 · 你完成了 d/t 站.
/// A failed team-progress read shows 网络状态暂未刷新 · 点击重试 instead.
struct PlayLeadBar: View {
    @Bindable var model: PlayExperienceCoordinator
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// MP lead-chapter-hold.js `releaseCue` → `diegetic(cue)`: one short line for a member when a chapter is released.
    @State private var releaseCue: String?

    var body: some View {
        VStack(spacing: 0) {
            barContent
            if let releaseCue {
                Label { Text(verbatim: releaseCue) } icon: { Image(systemName: "flag.fill") }
                    .font(.footnote.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.vertical, 6)
                    .cyGlass(in: Rectangle())
                    .transition(.opacity)
                    .accessibilityIdentifier("playx.leadBar.releaseCue")
            }
        }
        .onChange(of: model.leadReleaseCueCount) { _, _ in
            guard let cue = model.leadReleaseCue else { return }
            withAnimation(CYMotion.smooth) { releaseCue = cue }
            AccessibilityNotification.Announcement(cue).post()
            let shown = model.leadReleaseCueCount
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if model.leadReleaseCueCount == shown { withAnimation(CYMotion.smooth) { releaseCue = nil } }
            }
        }
    }

    @ViewBuilder private var barContent: some View {
        if model.leadReadFailed {
            Button {
                Task { await model.probeLead(context: model.interactionContext) }
            } label: {
                Label("playx.leadBar.retry", systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .frame(maxWidth: .infinity, minHeight: CYSpacing.minTouchTarget, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
            .cyGlass(in: Rectangle())
            .accessibilityIdentifier("playx.leadBar.retry")
        } else if let lead = model.lead, lead.showsLeadBar {
            bar(lead)
        }
    }

    private func bar(_ lead: PlayLeadProgress) -> some View {
        let stacked = dynamicTypeSize.isAccessibilitySize
        let barLayout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return barLayout {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                // MP index.wxss:275 `.lb-dot`: the play accent (mono ink) with a soft glow, the same in both states.
                Circle().fill(Color.primary).frame(width: 8, height: 8)
                    .shadow(color: Color.primary.opacity(0.35), radius: 3)
                    .accessibilityHidden(true)
                left(lead)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .lineLimit(stacked ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !stacked {
                Spacer(minLength: 8)
            }
            if !lead.ended {
                Text(lead.isLeader ? "playx.leadBar.leader" : "playx.leadBar.member")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(stacked ? nil : 1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .cyGlass(in: Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("playx.leadBar")
    }

    @ViewBuilder private func left(_ lead: PlayLeadProgress) -> some View {
        if lead.ended {
            let done = model.snapshot?.displayedDoneCount ?? 0
            let total = model.snapshot?.result.total ?? model.snapshot?.visibleNodes.count ?? 0
            Text("playx.leadBar.ended \(done) \(total)")
                .accessibilityLabel(Text("playx.leadBar.ended.a11y \(done) \(total)"))
        } else {
            let arrivedCount = lead.arrived ?? 0
            let arrivedTotal = lead.total ?? lead.members.count
            let arrived: Text = Text("playx.leadBar.arrived \(arrivedCount) \(arrivedTotal)")
                .accessibilityLabel(Text("playx.leadBar.arrived.a11y \(arrivedCount) \(arrivedTotal)"))
            if let chapter = lead.chapterName, !chapter.isEmpty {
                arrived + Text(verbatim: " · " + chapter)
            } else {
                arrived
            }
        }
    }
}
