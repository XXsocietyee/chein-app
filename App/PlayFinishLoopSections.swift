import SwiftUI
import UIKit

/// r17 L12 finish loop on the finish summary, mirroring the mini program finish sheet:
/// the next route sits right under the share action, then the route rating, the spoiler-free result grid
/// and the ending gallery. Every value is the server's (`PostGameFinishLoop`); sharing never grants a reward.
@MainActor struct PlayFinishLoopSections: View {
    let loop: PostGameFinishLoop
    var routeDestination: ((Int) -> AnyView)? = nil
    @State private var copied = false

    var body: some View {
        if let next = loop.nextRoute { nextRouteSection(next) }
        if let rating = loop.rating {
            Section {
                LabeledContent {
                    Text(verbatim: rating.grade).font(.largeTitle.weight(.heavy)).accessibilityIdentifier("playx.finishLoop.grade")
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("playx.finishLoop.rating")
                        if let percent = rating.percent {
                            Text("playx.finishLoop.ratingPercent \(percent)").font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        if let grid = loop.grid { gridSection(grid) }
        if let gallery = loop.gallery { gallerySection(gallery) }
    }

    @ViewBuilder private func nextRouteSection(_ next: PostGameFinishLoop.NextRoute) -> some View {
        let now = Date()
        let row = VStack(alignment: .leading, spacing: 4) {
            Text("playx.finishLoop.nextRoute").font(.caption).foregroundStyle(.secondary)
            Text(verbatim: next.title ?? "").font(.headline)
            if let meta = next.meta { Text(verbatim: meta).font(.caption).foregroundStyle(.secondary) }
            // iOS commerce gate: while purchases are off the next route shows no price and no limited-time offer.
            if MPCommerceGate.purchasesEnabled {
                HStack(spacing: 6) {
                    Text(verbatim: "¥" + NSDecimalNumber(decimal: next.shownPrice(now: now)).stringValue).font(.body.monospacedDigit().weight(.semibold))
                    if next.offerActive(now: now) {
                        Text(verbatim: "¥" + NSDecimalNumber(decimal: next.price).stringValue).font(.caption).strikethrough().foregroundStyle(.secondary)
                    }
                }
                if let percent = next.offerPercentOff, let hours = next.hoursLeft(now: now) {
                    Text("playx.finishLoop.offer \(percent) \(hours)").font(.caption).foregroundStyle(.tint)
                }
            }
        }
        Section {
            if let routeDestination {
                NavigationLink { routeDestination(next.topicID) } label: { row }
                    .accessibilityIdentifier("playx.finishLoop.nextRoute")
            } else {
                row.accessibilityIdentifier("playx.finishLoop.nextRoute")
            }
        }
    }

    private func gridSection(_ grid: PostGameFinishLoop.ShareGrid) -> some View {
        Section {
            HStack(spacing: 6) {
                ForEach(Array(grid.cells.enumerated()), id: \.offset) { _, cell in
                    RoundedRectangle(cornerRadius: 4).fill(Self.color(cell)).frame(width: 22, height: 22)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: grid.text))
            HStack {
                ShareLink(item: grid.text) { Label("playx.finishLoop.shareGrid", systemImage: "square.and.arrow.up") }
                    .accessibilityIdentifier("playx.finishLoop.shareGrid")
                Spacer()
                Button {
                    UIPasteboard.general.string = grid.text
                    copied = true
                } label: {
                    Label(copied ? LocalizedStringKey("playx.finishLoop.copied") : LocalizedStringKey("playx.finishLoop.copy"),
                          systemImage: copied ? "checkmark" : "doc.on.doc")
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("playx.finishLoop.copy")
            }
        } header: {
            Text("playx.finishLoop.grid")
        }
    }

    private func gallerySection(_ gallery: PostGameFinishLoop.Gallery) -> some View {
        Section {
            ForEach(gallery.items) { item in
                LabeledContent {
                    if let share = item.sharePercent { Text("playx.finishLoop.share \(share)").monospacedDigit() }
                } label: {
                    if item.achieved {
                        Label { Text(verbatim: item.title ?? "") } icon: { Image(systemName: "seal.fill") }
                    } else {
                        Label { Text("playx.finishLoop.locked") } icon: { Image(systemName: "questionmark.diamond") }
                            .foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("playx.finishLoop.gallery \(gallery.achieved) \(gallery.total)")
        }
        .accessibilityIdentifier("playx.finishLoop.gallery")
    }

    private static func color(_ cell: PostGameFinishLoop.ShareGrid.Cell) -> Color {
        switch cell {
        case .perfect: return .green
        case .hinted: return .yellow
        case .revealed: return .orange
        case .skipped: return .gray
        case .done: return .blue // default-ok: share-grid square colours follow the mini program's 🟩🟨🟧⬜🟦 grid
        }
    }
}

/// r17 D8: "活动还剩 X 分钟" capsule for the play header. Reads only the server's `playUntil`; refreshes every 30 s.
@MainActor struct PlayEndCountdownCapsule: View {
    let until: Date?
    let inGrace: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            switch PlayEndCountdown.phase(until: until, inGrace: inGrace, now: context.date) {
            case .endsIn(let minutes)?:
                CYGlassCapsule { Text("playx.run.endsIn \(minutes)").cyText(.caption).foregroundStyle(.white) }
                    .accessibilityIdentifier("playx.run.endCountdown")
            case .graceLeft(let minutes)?:
                CYGlassCapsule { Text("playx.run.graceLeft \(minutes)").cyText(.caption).foregroundStyle(.white) }
                    .accessibilityIdentifier("playx.run.endCountdown")
            case nil:
                EmptyView()
            }
        }
    }
}
